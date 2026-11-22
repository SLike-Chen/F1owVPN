/*
 * Copyright (C) 2012-2019 Tobias Brunner
 * HSR Hochschule fuer Technik Rapperswil
 *
 * This program is free software; you can redistribute it and/or modify it
 * under the terms of the GNU General Public License as published by the
 * Free Software Foundation; either version 2 of the License, or (at your
 * option) any later version.  See <http://www.fsf.org/copyleft/gpl.txt>.
 *
 * This program is distributed in the hope that it will be useful, but
 * WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY
 * or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General Public License
 * for more details.
 */

package org.strongswan.android.logic;

import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.net.ConnectivityManager;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.net.NetworkRequest;
import android.os.Build;
import android.os.SystemClock;

import java.util.HashSet;
import java.util.LinkedList;
import java.util.Set;

public class NetworkManager extends BroadcastReceiver implements Runnable
{
	private static final long INITIAL_BURST_GRACE_MS = 800L;

	private final Context mContext;
	private volatile boolean mRegistered;
	private volatile long mRegisteredAtMs;
	private ConnectivityManager.NetworkCallback mCallback;
	private Thread mEventNotifier;
	private final Set<Network> mNetworks = new HashSet<>();
	private LinkedList<Boolean> mEvents = new LinkedList<>();

	public NetworkManager(Context context)
	{
		mContext = context;

		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N)
		{
			mCallback = new ConnectivityManager.NetworkCallback()
			{
				@Override
				public void onAvailable(Network network)
				{
					synchronized (NetworkManager.this)
					{
						boolean wasEmpty = mNetworks.isEmpty();
						boolean added = mNetworks.add(network);
						if (!added) return;
						long elapsed = SystemClock.elapsedRealtime() - mRegisteredAtMs;
						if (elapsed > INITIAL_BURST_GRACE_MS && wasEmpty)
						{
							mEvents.addLast(true);
							NetworkManager.this.notifyAll();
						}
					}
				}

				@Override
				public void onLost(Network network)
				{
					synchronized (NetworkManager.this)
					{
						boolean removed = mNetworks.remove(network);
						if (!removed) return;
						if (mNetworks.isEmpty())
						{
							mEvents.addLast(false);
							NetworkManager.this.notifyAll();
						}
						else if ((SystemClock.elapsedRealtime() - mRegisteredAtMs) > INITIAL_BURST_GRACE_MS)
						{
							mEvents.addLast(true);
							NetworkManager.this.notifyAll();
						}
					}
				}
			};
		}
	}

	public void Register()
	{
		synchronized (this)
		{
			mEvents.clear();
			mNetworks.clear();
		}
		mRegisteredAtMs = SystemClock.elapsedRealtime();
		mRegistered = true;
		mEventNotifier = new Thread(this);
		mEventNotifier.start();
		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N)
		{
			ConnectivityManager cm = mContext.getSystemService(ConnectivityManager.class);
			/* Track only real internet-capable underlying networks (ignores IMS/MMS/VPN)
			 * so MOBIKE does not reset IKE_SA during transient cellular/Wi-Fi telemetry. */
			NetworkRequest request = new NetworkRequest.Builder()
					.addCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
					.addCapability(NetworkCapabilities.NET_CAPABILITY_NOT_VPN)
					.build();
			cm.registerNetworkCallback(request, mCallback);
		}
		else
		{
			registerLegacyReceiver();
		}
	}

	@SuppressWarnings("deprecation")
	private void registerLegacyReceiver()
	{
		/* deprecated since API level 28 */
		mContext.registerReceiver(this, new IntentFilter(ConnectivityManager.CONNECTIVITY_ACTION));
	}

	public void Unregister()
	{
		if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N)
		{
			ConnectivityManager cm = mContext.getSystemService(ConnectivityManager.class);
			cm.unregisterNetworkCallback(mCallback);
		}
		else
		{
			mContext.unregisterReceiver(this);
		}
		mRegistered = false;
		synchronized (this)
		{
			mNetworks.clear();
			notifyAll();
		}
		try
		{
			mEventNotifier.join();
			mEventNotifier = null;
		}
		catch (InterruptedException e)
		{
			e.printStackTrace();
		}
	}

	@SuppressWarnings("deprecation")
	public boolean isConnected()
	{
		/* deprecated since API level 29 */
		ConnectivityManager cm = (ConnectivityManager)mContext.getSystemService(Context.CONNECTIVITY_SERVICE);
		android.net.NetworkInfo info = null;
		if (cm != null)
		{
			info = cm.getActiveNetworkInfo();
		}
		return info != null && info.isConnected();
	}

	@Override
	public void onReceive(Context context, Intent intent)
	{
		synchronized (this)
		{
			mEvents.addLast(isConnected());
			notifyAll();
		}
	}

	@Override
	public void run()
	{
		while (mRegistered)
		{
			boolean connected;

			synchronized (this)
			{
				try
				{
					while (mRegistered && mEvents.isEmpty())
					{
						wait();
					}
				}
				catch (InterruptedException ex)
				{
					break;
				}
				if (!mRegistered)
				{
					break;
				}
				connected = mEvents.removeFirst();
			}
			/* call the native parts without holding the lock */
			networkChanged(!connected);
		}
	}

	/**
	 * Notify the native parts about a network change
	 *
	 * @param disconnected true if no connection is available at the moment
	 */
	public native void networkChanged(boolean disconnected);
}
