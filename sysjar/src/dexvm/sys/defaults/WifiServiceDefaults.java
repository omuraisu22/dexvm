package dexvm.sys;

// gendef.py が書いた: まだ本当には書いていないメソッドの、安全な既定の答え（空・0・false・null）。
// 本当の答えは係（WifiService）の方に書く。そちらに書くと、こちらは使われない。
@SuppressWarnings({"unchecked", "rawtypes"})
public abstract class WifiServiceDefaults extends android.net.wifi.IWifiManager.Stub {
    protected WifiServiceDefaults() { super(); }
    @Override public void addCustomDhcpOptions(android.net.wifi.WifiSsid p0, byte[] p1, java.util.List<android.net.DhcpOption> p2) { throw DefHit.deny("WifiService.addCustomDhcpOptions", "android.permission.NETWORK_SETTINGS"); }
    @Override public void addLocalOnlyDisconnectionStatusListener(android.net.wifi.ILocalOnlyDisconnectionStatusListener p0, java.lang.String p1) { DefHit.need("WifiService.addLocalOnlyDisconnectionStatusListener", "android.permission.ACCESS_WIFI_STATE");}
    @Override public void addOnWifiUsabilityStatsListener(android.net.wifi.IOnWifiUsabilityStatsListener p0) { throw DefHit.deny("WifiService.addOnWifiUsabilityStatsListener", "android.permission.WIFI_UPDATE_USABILITY_STATS_SCORE"); }
    @Override public void addQosPolicies(java.util.List<android.net.wifi.QosPolicyParams> p0, android.os.IBinder p1, java.lang.String p2, android.net.wifi.IListListener p3) { throw DefHit.deny("WifiService.addQosPolicies", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void addRestrictAutoJoinToSubIdCallback(android.net.wifi.IRestrictAutoJoinToSubIdCallback p0) { throw DefHit.deny("WifiService.addRestrictAutoJoinToSubIdCallback", "android.permission.NETWORK_SETTINGS"); }
    @Override public void addWifiLowLatencyLockListener(android.net.wifi.IWifiLowLatencyLockListener p0) { throw DefHit.deny("WifiService.addWifiLowLatencyLockListener", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void addWifiNetworkStateChangedListener(android.net.wifi.IWifiNetworkStateChangedListener p0) { throw DefHit.deny("WifiService.addWifiNetworkStateChangedListener", "android.permission.NETWORK_SETTINGS"); }
    @Override public void addWifiStateChangedListener(android.net.wifi.IWifiStateChangedListener p0) { DefHit.need("WifiService.addWifiStateChangedListener", "android.permission.ACCESS_WIFI_STATE");}
    @Override public void addWifiVerboseLoggingStatusChangedListener(android.net.wifi.IWifiVerboseLoggingStatusChangedListener p0) { DefHit.need("WifiService.addWifiVerboseLoggingStatusChangedListener", "android.permission.ACCESS_WIFI_STATE");}
    @Override public void allowAutojoin(int p0, boolean p1) { throw DefHit.deny("WifiService.allowAutojoin", "android.permission.NETWORK_SETTINGS"); }
    @Override public void allowAutojoinPasspoint(java.lang.String p0, boolean p1) { throw DefHit.deny("WifiService.allowAutojoinPasspoint", "android.permission.NETWORK_SETTINGS"); }
    @Override public void clearExternalPnoScanRequest() { /* 本物と同じ答え */ }
    @Override public void clearOverrideCountryCode() { throw DefHit.deny("WifiService.clearOverrideCountryCode", "android.permission.MANAGE_WIFI_COUNTRY_CODE"); }
    @Override public void clearWifiConnectedNetworkScorer() { throw DefHit.deny("WifiService.clearWifiConnectedNetworkScorer", "android.permission.WIFI_UPDATE_USABILITY_STATS_SCORE"); }
    @Override public void connect(android.net.wifi.WifiConfiguration p0, int p1, android.net.wifi.IActionListener p2, java.lang.String p3, android.os.Bundle p4) { throw DefHit.deny("WifiService.connect", "android.permission.NETWORK_MANAGED_PROVISIONING"); }
    @Override public void disableEphemeralNetwork(java.lang.String p0, java.lang.String p1) { throw DefHit.deny("WifiService.disableEphemeralNetwork", "android.permission.NETWORK_SETTINGS"); }
    @Override public void disableMscs() { throw DefHit.deny("WifiService.disableMscs", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void disallowCurrentSuggestedNetwork(android.net.wifi.BlockingOption p0, java.lang.String p1) { DefHit.need("WifiService.disallowCurrentSuggestedNetwork", "android.permission.CHANGE_WIFI_STATE");}
    @Override public void enableMscs(android.net.wifi.MscsParams p0) { throw DefHit.deny("WifiService.enableMscs", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void enableVerboseLogging(int p0) { throw DefHit.denyMsg("WifiService.enableVerboseLogging", "Caller has neither NETWORK_SETTING nor dump permissions"); }
    @Override public void factoryReset(java.lang.String p0) { throw DefHit.deny("WifiService.factoryReset", "android.permission.NETWORK_SETTINGS"); }
    @Override public void forget(int p0, android.net.wifi.IActionListener p1) { throw DefHit.deny("WifiService.forget", "android.permission.NETWORK_MANAGED_PROVISIONING"); }
    @Override public java.util.Map getAllMatchingPasspointProfilesForScanResults(java.util.List<android.net.wifi.ScanResult> p0) { throw DefHit.deny("WifiService.getAllMatchingPasspointProfilesForScanResults", "android.permission.NETWORK_SETTINGS"); }
    @Override public void getAutojoinDisallowedSecurityTypes(android.net.wifi.IIntegerListener p0, android.os.Bundle p1) { throw DefHit.deny("WifiService.getAutojoinDisallowedSecurityTypes", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void getBssidBlocklist(java.util.List<android.net.wifi.WifiSsid> p0, android.net.wifi.IMacAddressListListener p1) { throw DefHit.deny("WifiService.getBssidBlocklist", "android.permission.NETWORK_SETTINGS"); }
    @Override public java.lang.String getCountryCode(java.lang.String p0, java.lang.String p1) { DefHit.need("WifiService.getCountryCode", "android.permission.ACCESS_COARSE_LOCATION"); return null; }
    @Override public java.lang.String getCurrentNetworkWpsNfcConfigurationToken() { throw DefHit.deny("WifiService.getCurrentNetworkWpsNfcConfigurationToken", "android.permission.NETWORK_STACK"); }
    @Override public java.lang.String[] getFactoryMacAddresses() { throw DefHit.deny("WifiService.getFactoryMacAddresses", "android.permission.NETWORK_SETTINGS"); }
    @Override public void getLastCallerInfoForApi(int p0, android.net.wifi.ILastCallerListener p1) { throw DefHit.deny("WifiService.getLastCallerInfoForApi", "android.permission.NETWORK_SETTINGS"); }
    @Override public void getLinkLayerStatsPollingInterval(android.net.wifi.IIntegerListener p0) { throw DefHit.deny("WifiService.getLinkLayerStatsPollingInterval", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public java.util.Map getMatchingOsuProviders(java.util.List<android.net.wifi.ScanResult> p0) { throw DefHit.deny("WifiService.getMatchingOsuProviders", "android.permission.NETWORK_SETTINGS"); }
    @Override public java.util.Map getMatchingPasspointConfigsForOsuProviders(java.util.List<android.net.wifi.hotspot2.OsuProvider> p0) { throw DefHit.deny("WifiService.getMatchingPasspointConfigsForOsuProviders", "android.permission.NETWORK_SETTINGS"); }
    @Override public java.util.Map getMatchingScanResults(java.util.List<android.net.wifi.WifiNetworkSuggestion> p0, java.util.List<android.net.wifi.ScanResult> p1, java.lang.String p2, java.lang.String p3) { throw DefHit.deny("WifiService.getMatchingScanResults", "android.permission.NETWORK_SETTINGS"); }
    @Override public void getMaxMloAssociationLinkCount(android.net.wifi.IIntegerListener p0, android.os.Bundle p1) { throw DefHit.deny("WifiService.getMaxMloAssociationLinkCount", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void getMaxMloStrLinkCount(android.net.wifi.IIntegerListener p0, android.os.Bundle p1) { throw DefHit.deny("WifiService.getMaxMloStrLinkCount", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void getMloMode(android.net.wifi.IIntegerListener p0) { throw DefHit.deny("WifiService.getMloMode", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void getNetworkSelectionConfig(android.net.wifi.IWifiNetworkSelectionConfigListener p0) { throw DefHit.deny("WifiService.getNetworkSelectionConfig", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public java.lang.String[] getOemPrivilegedWifiAdminPackages() { /* 本物と同じ答え */ return new java.lang.String[0]; }
    @Override public void getPerSsidRoamingModes(java.lang.String p0, android.net.wifi.IMapListener p1) { throw DefHit.deny("WifiService.getPerSsidRoamingModes", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public com.android.wifi.x.com.android.modules.utils.ParceledListSlice getPrivilegedConfiguredNetworks(java.lang.String p0, java.lang.String p1, android.os.Bundle p2) { throw DefHit.deny("WifiService.getPrivilegedConfiguredNetworks", "android.permission.READ_WIFI_CREDENTIAL"); }
    @Override public android.net.wifi.WifiConfiguration getPrivilegedConnectedNetwork(java.lang.String p0, java.lang.String p1, android.os.Bundle p2) { throw DefHit.deny("WifiService.getPrivilegedConnectedNetwork", "android.permission.READ_WIFI_CREDENTIAL"); }
    @Override public android.net.wifi.SoftApConfiguration getSoftApConfiguration() { throw DefHit.deny("WifiService.getSoftApConfiguration", "android.permission.NETWORK_SETTINGS"); }
    @Override public com.android.wifi.x.com.android.modules.utils.ParceledListSlice getSsidsAllowlist(java.lang.String p0) { throw DefHit.deny("WifiService.getSsidsAllowlist", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void getStatsTwtSession(int p0, android.net.wifi.ITwtStatsListener p1, android.os.Bundle p2) { throw DefHit.deny("WifiService.getStatsTwtSession", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void getSupportedInterfaceNames(android.net.wifi.IListListener p0) { throw DefHit.deny("WifiService.getSupportedInterfaceNames", "android.permission.MANAGE_WIFI_INTERFACES"); }
    @Override public void getSupportedSimultaneousBandCombinations(android.net.wifi.IWifiBandsListener p0, android.os.Bundle p1) { throw DefHit.deny("WifiService.getSupportedSimultaneousBandCombinations", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void getTwtCapabilities(android.net.wifi.ITwtCapabilitiesListener p0, android.os.Bundle p1) { throw DefHit.deny("WifiService.getTwtCapabilities", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public android.net.wifi.WifiConfiguration getWifiApConfiguration() { throw DefHit.deny("WifiService.getWifiApConfiguration", "android.permission.OVERRIDE_WIFI_CONFIG"); }
    @Override public com.android.wifi.x.com.android.modules.utils.ParceledListSlice<android.net.wifi.WifiConfiguration> getWifiConfigForMatchedNetworkSuggestionsSharedWithUser(java.util.List<android.net.wifi.ScanResult> p0) { throw DefHit.deny("WifiService.getWifiConfigForMatchedNetworkSuggestionsSharedWithUser", "android.permission.NETWORK_SETTINGS"); }
    @Override public com.android.wifi.x.com.android.modules.utils.ParceledListSlice<android.net.wifi.WifiConfiguration> getWifiConfigsForPasspointProfiles(java.util.List<java.lang.String> p0) { throw DefHit.deny("WifiService.getWifiConfigsForPasspointProfiles", "android.permission.NETWORK_SETTINGS"); }
    @Override public void initializeMulticastFiltering() { DefHit.need("WifiService.initializeMulticastFiltering", "android.permission.CHANGE_WIFI_MULTICAST_STATE");}
    @Override public boolean isDefaultCoexAlgorithmEnabled() { /* 本物と同じ答え */ return false; }
    @Override public void isOpenNetworkNotifierEnabled(android.net.wifi.IBooleanListener p0) { throw DefHit.deny("WifiService.isOpenNetworkNotifierEnabled", "android.permission.NETWORK_SETTINGS"); }
    @Override public boolean isThirdPartyAppEnablingWifiConfirmationDialogEnabled() { throw DefHit.deny("WifiService.isThirdPartyAppEnablingWifiConfirmationDialogEnabled", "android.permission.NETWORK_SETTINGS"); }
    @Override public boolean isUsdPublisherSupported() { throw DefHit.deny("WifiService.isUsdPublisherSupported", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public boolean isUsdSubscriberSupported() { throw DefHit.deny("WifiService.isUsdSubscriberSupported", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public int matchProviderWithCurrentNetwork(java.lang.String p0) { /* 本物と同じ答え */ return (int) 0; }
    @Override public void notifyMinimumRequiredWifiSecurityLevelChanged(int p0) { throw DefHit.deny("WifiService.notifyMinimumRequiredWifiSecurityLevelChanged", "android.permission.MANAGE_DEVICE_ADMINS"); }
    @Override public void notifyWifiSsidPolicyChanged(int p0, java.util.List<android.net.wifi.WifiSsid> p1) { throw DefHit.deny("WifiService.notifyWifiSsidPolicyChanged", "android.permission.MANAGE_DEVICE_ADMINS"); }
    @Override public void queryLastConfiguredTetheredApPassphraseSinceBoot(android.net.wifi.IStringListener p0) { throw DefHit.deny("WifiService.queryLastConfiguredTetheredApPassphraseSinceBoot", "android.permission.NETWORK_SETTINGS"); }
    @Override public void queryPasspointIcon(long p0, java.lang.String p1) { DefHit.need("WifiService.queryPasspointIcon", "android.permission.ACCESS_WIFI_STATE");}
    @Override public void queryPrivilegedConfiguredNetworks(android.net.wifi.IPrivilegedConfiguredNetworksListener p0, android.os.Bundle p1) { throw DefHit.deny("WifiService.queryPrivilegedConfiguredNetworks", "android.permission.NETWORK_SETTINGS"); }
    @Override public void querySendDhcpHostnameRestriction(java.lang.String p0, android.net.wifi.IIntegerListener p1) { throw DefHit.deny("WifiService.querySendDhcpHostnameRestriction", "android.permission.NETWORK_SETTINGS"); }
    @Override public void queryWepAllowed(android.net.wifi.IBooleanListener p0) { throw DefHit.deny("WifiService.queryWepAllowed", "android.permission.NETWORK_SETTINGS"); }
    @Override public void refreshMacRandomization(int p0) { throw DefHit.deny("WifiService.refreshMacRandomization", "android.permission.NETWORK_SETTINGS"); }
    @Override public void registerCoexCallback(android.net.wifi.ICoexCallback p0) { throw DefHit.deny("WifiService.registerCoexCallback", "android.permission.WIFI_ACCESS_COEX_UNSAFE_CHANNELS"); }
    @Override public void registerDriverCountryCodeChangedListener(android.net.wifi.IOnWifiDriverCountryCodeChangedListener p0, java.lang.String p1, java.lang.String p2) { DefHit.need("WifiService.registerDriverCountryCodeChangedListener", "android.permission.ACCESS_COARSE_LOCATION");}
    @Override public void registerLocalOnlyHotspotSoftApCallback(android.net.wifi.ISoftApCallback p0, android.os.Bundle p1) { DefHit.need("WifiService.registerLocalOnlyHotspotSoftApCallback", "android.permission.NEARBY_WIFI_DEVICES");}
    @Override public void registerNetworkRequestMatchCallback(android.net.wifi.INetworkRequestMatchCallback p0) { throw DefHit.deny("WifiService.registerNetworkRequestMatchCallback", "android.permission.NETWORK_SETTINGS"); }
    @Override public void registerScanResultsCallback(android.net.wifi.IScanResultsCallback p0) { DefHit.need("WifiService.registerScanResultsCallback", "android.permission.ACCESS_WIFI_STATE");}
    @Override public void registerSoftApCallback(android.net.wifi.ISoftApCallback p0) { throw DefHit.deny("WifiService.registerSoftApCallback", "android.permission.NETWORK_SETTINGS"); }
    @Override public void registerSubsystemRestartCallback(android.net.wifi.ISubsystemRestartCallback p0) { DefHit.need("WifiService.registerSubsystemRestartCallback", "android.permission.ACCESS_WIFI_STATE");}
    @Override public void registerTrafficStateCallback(android.net.wifi.ITrafficStateCallback p0) { throw DefHit.deny("WifiService.registerTrafficStateCallback", "android.permission.NETWORK_SETTINGS"); }
    @Override public void removeAllQosPolicies(java.lang.String p0) { throw DefHit.deny("WifiService.removeAllQosPolicies", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void removeAppState(int p0, java.lang.String p1) { throw DefHit.deny("WifiService.removeAppState", "android.permission.NETWORK_SETTINGS"); }
    @Override public void removeCustomDhcpOptions(android.net.wifi.WifiSsid p0, byte[] p1) { throw DefHit.deny("WifiService.removeCustomDhcpOptions", "android.permission.NETWORK_SETTINGS"); }
    @Override public void removeLocalOnlyConnectionStatusListener(android.net.wifi.ILocalOnlyConnectionStatusListener p0, java.lang.String p1) { DefHit.need("WifiService.removeLocalOnlyConnectionStatusListener", "android.permission.ACCESS_WIFI_STATE");}
    @Override public void removeLocalOnlyDisconnectionStatusListener(android.net.wifi.ILocalOnlyDisconnectionStatusListener p0, java.lang.String p1) { DefHit.need("WifiService.removeLocalOnlyDisconnectionStatusListener", "android.permission.ACCESS_WIFI_STATE");}
    @Override public void removeOnWifiUsabilityStatsListener(android.net.wifi.IOnWifiUsabilityStatsListener p0) { throw DefHit.deny("WifiService.removeOnWifiUsabilityStatsListener", "android.permission.WIFI_UPDATE_USABILITY_STATS_SCORE"); }
    @Override public void removePerSsidRoamingMode(android.net.wifi.WifiSsid p0, java.lang.String p1) { throw DefHit.deny("WifiService.removePerSsidRoamingMode", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void removeQosPolicies(int[] p0, java.lang.String p1) { throw DefHit.deny("WifiService.removeQosPolicies", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void removeRestrictAutoJoinToSubIdCallback(android.net.wifi.IRestrictAutoJoinToSubIdCallback p0) { throw DefHit.deny("WifiService.removeRestrictAutoJoinToSubIdCallback", "android.permission.NETWORK_SETTINGS"); }
    @Override public void removeSuggestionUserApprovalStatusListener(android.net.wifi.ISuggestionUserApprovalStatusListener p0, java.lang.String p1) { DefHit.need("WifiService.removeSuggestionUserApprovalStatusListener", "android.permission.ACCESS_WIFI_STATE");}
    @Override public void removeWifiLowLatencyLockListener(android.net.wifi.IWifiLowLatencyLockListener p0) { /* 本物と同じ答え */ }
    @Override public void removeWifiNetworkStateChangedListener(android.net.wifi.IWifiNetworkStateChangedListener p0) { /* 本物と同じ答え */ }
    @Override public void removeWifiStateChangedListener(android.net.wifi.IWifiStateChangedListener p0) { DefHit.need("WifiService.removeWifiStateChangedListener", "android.permission.ACCESS_WIFI_STATE");}
    @Override public void removeWifiVerboseLoggingStatusChangedListener(android.net.wifi.IWifiVerboseLoggingStatusChangedListener p0) { DefHit.need("WifiService.removeWifiVerboseLoggingStatusChangedListener", "android.permission.ACCESS_WIFI_STATE");}
    @Override public void replyToP2pInvitationReceivedDialog(int p0, boolean p1, java.lang.String p2) { throw DefHit.deny("WifiService.replyToP2pInvitationReceivedDialog", "android.permission.NETWORK_SETTINGS"); }
    @Override public void replyToSimpleDialog(int p0, int p1) { throw DefHit.deny("WifiService.replyToSimpleDialog", "android.permission.NETWORK_SETTINGS"); }
    @Override public void restartWifiSubsystem() { throw DefHit.deny("WifiService.restartWifiSubsystem", "android.permission.RESTART_WIFI_SUBSYSTEM"); }
    @Override public void restoreBackupData(byte[] p0) { throw DefHit.deny("WifiService.restoreBackupData", "android.permission.NETWORK_SETTINGS"); }
    @Override public android.net.wifi.SoftApConfiguration restoreSoftApBackupData(byte[] p0) { throw DefHit.deny("WifiService.restoreSoftApBackupData", "android.permission.NETWORK_SETTINGS"); }
    @Override public void restoreSupplicantBackupData(byte[] p0, byte[] p1) { throw DefHit.deny("WifiService.restoreSupplicantBackupData", "android.permission.NETWORK_SETTINGS"); }
    @Override public void restoreWifiBackupData(byte[] p0) { throw DefHit.deny("WifiService.restoreWifiBackupData", "android.permission.NETWORK_SETTINGS"); }
    @Override public byte[] retrieveBackupData() { throw DefHit.deny("WifiService.retrieveBackupData", "android.permission.NETWORK_SETTINGS"); }
    @Override public byte[] retrieveSoftApBackupData() { throw DefHit.deny("WifiService.retrieveSoftApBackupData", "android.permission.NETWORK_SETTINGS"); }
    @Override public void retrieveWifiBackupData(android.net.wifi.IByteArrayListener p0) { throw DefHit.deny("WifiService.retrieveWifiBackupData", "android.permission.NETWORK_SETTINGS"); }
    @Override public void save(android.net.wifi.WifiConfiguration p0, android.net.wifi.IActionListener p1, java.lang.String p2) { throw DefHit.deny("WifiService.save", "android.permission.NETWORK_MANAGED_PROVISIONING"); }
    @Override public void setAutoWakeupEnabled(boolean p0) { throw DefHit.deny("WifiService.setAutoWakeupEnabled", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setAutojoinDisallowedSecurityTypes(int p0, android.os.Bundle p1) { throw DefHit.deny("WifiService.setAutojoinDisallowedSecurityTypes", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void setCarrierNetworkOffloadEnabled(int p0, boolean p1, boolean p2) { throw DefHit.deny("WifiService.setCarrierNetworkOffloadEnabled", "android.permission.NETWORK_CARRIER_PROVISIONING"); }
    @Override public void setCoexUnsafeChannels(java.util.List<android.net.wifi.CoexUnsafeChannel> p0, int p1) { throw DefHit.deny("WifiService.setCoexUnsafeChannels", "android.permission.WIFI_UPDATE_COEX_UNSAFE_CHANNELS"); }
    @Override public void setD2dAllowedWhenInfraStaDisabled(boolean p0) { throw DefHit.deny("WifiService.setD2dAllowedWhenInfraStaDisabled", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setDefaultCountryCode(java.lang.String p0) { throw DefHit.deny("WifiService.setDefaultCountryCode", "android.permission.MANAGE_WIFI_COUNTRY_CODE"); }
    @Override public void setDeviceMobilityState(int p0) { throw DefHit.deny("WifiService.setDeviceMobilityState", "android.permission.WIFI_SET_DEVICE_MOBILITY_STATE"); }
    @Override public void setEmergencyScanRequestInProgress(boolean p0) { throw DefHit.deny("WifiService.setEmergencyScanRequestInProgress", "android.permission.NETWORK_STACK"); }
    @Override public void setExternalPnoScanRequest(android.os.IBinder p0, android.net.wifi.IPnoScanResultsCallback p1, java.util.List<android.net.wifi.WifiSsid> p2, int[] p3, java.lang.String p4, java.lang.String p5) { throw DefHit.deny("WifiService.setExternalPnoScanRequest", "android.permission.REQUEST_COMPANION_PROFILE_AUTOMOTIVE_PROJECTION"); }
    @Override public void setLinkLayerStatsPollingInterval(int p0) { throw DefHit.deny("WifiService.setLinkLayerStatsPollingInterval", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void setMacRandomizationSettingPasspointEnabled(java.lang.String p0, boolean p1) { throw DefHit.deny("WifiService.setMacRandomizationSettingPasspointEnabled", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setMloMode(int p0, android.net.wifi.IBooleanListener p1) { throw DefHit.deny("WifiService.setMloMode", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void setNetworkSelectionConfig(android.net.wifi.WifiNetworkSelectionConfig p0) { throw DefHit.deny("WifiService.setNetworkSelectionConfig", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void setOneShotScreenOnConnectivityScanDelayMillis(int p0) { throw DefHit.deny("WifiService.setOneShotScreenOnConnectivityScanDelayMillis", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void setOpenNetworkNotifierEnabled(boolean p0) { throw DefHit.deny("WifiService.setOpenNetworkNotifierEnabled", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setOverrideCountryCode(java.lang.String p0) { throw DefHit.deny("WifiService.setOverrideCountryCode", "android.permission.MANAGE_WIFI_COUNTRY_CODE"); }
    @Override public void setPasspointMeteredOverride(java.lang.String p0, int p1) { throw DefHit.deny("WifiService.setPasspointMeteredOverride", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setPerSsidRoamingMode(android.net.wifi.WifiSsid p0, int p1, java.lang.String p2) { throw DefHit.deny("WifiService.setPerSsidRoamingMode", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void setPnoScanEnabled(boolean p0, boolean p1, java.lang.String p2) { throw DefHit.deny("WifiService.setPnoScanEnabled", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void setScanAlwaysAvailable(boolean p0, java.lang.String p1) { throw DefHit.deny("WifiService.setScanAlwaysAvailable", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setScanThrottleEnabled(boolean p0) { throw DefHit.deny("WifiService.setScanThrottleEnabled", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setScreenOffScanSchedule(int p0, int p1, int p2, int p3) { throw DefHit.deny("WifiService.setScreenOffScanSchedule", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void setScreenOnScanSchedule(int[] p0, int[] p1) { throw DefHit.deny("WifiService.setScreenOnScanSchedule", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void setSendDhcpHostnameRestriction(java.lang.String p0, int p1) { throw DefHit.deny("WifiService.setSendDhcpHostnameRestriction", "android.permission.NETWORK_SETTINGS"); }
    @Override public boolean setSoftApConfiguration(android.net.wifi.SoftApConfiguration p0, java.lang.String p1) { throw DefHit.deny("WifiService.setSoftApConfiguration", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setSsidsAllowlist(java.lang.String p0, java.util.List<android.net.wifi.WifiSsid> p1) { throw DefHit.deny("WifiService.setSsidsAllowlist", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public boolean setStaConcurrencyForMultiInternetMode(int p0) { throw DefHit.deny("WifiService.setStaConcurrencyForMultiInternetMode", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setThirdPartyAppEnablingWifiConfirmationDialogEnabled(boolean p0) { throw DefHit.deny("WifiService.setThirdPartyAppEnablingWifiConfirmationDialogEnabled", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setWepAllowed(boolean p0) { throw DefHit.deny("WifiService.setWepAllowed", "android.permission.NETWORK_SETTINGS"); }
    @Override public boolean setWifiApConfiguration(android.net.wifi.WifiConfiguration p0, java.lang.String p1) { throw DefHit.deny("WifiService.setWifiApConfiguration", "android.permission.OVERRIDE_WIFI_CONFIG"); }
    @Override public boolean setWifiConnectedNetworkScorer(android.os.IBinder p0, android.net.wifi.IWifiConnectedNetworkScorer p1) { throw DefHit.deny("WifiService.setWifiConnectedNetworkScorer", "android.permission.WIFI_UPDATE_USABILITY_STATS_SCORE"); }
    @Override public void setWifiPasspointEnabled(boolean p0) { throw DefHit.deny("WifiService.setWifiPasspointEnabled", "android.permission.NETWORK_SETTINGS"); }
    @Override public boolean setWifiScoringEnabled(boolean p0) { throw DefHit.deny("WifiService.setWifiScoringEnabled", "android.permission.NETWORK_SETTINGS"); }
    @Override public void setupTwtSession(android.net.wifi.twt.TwtRequest p0, android.net.wifi.ITwtCallback p1, android.os.Bundle p2) { throw DefHit.deny("WifiService.setupTwtSession", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void startDppAsConfiguratorInitiator(android.os.IBinder p0, java.lang.String p1, java.lang.String p2, int p3, int p4, android.net.wifi.IDppCallback p5) { throw DefHit.deny("WifiService.startDppAsConfiguratorInitiator", "android.permission.NETWORK_SETTINGS"); }
    @Override public void startDppAsEnrolleeInitiator(android.os.IBinder p0, java.lang.String p1, android.net.wifi.IDppCallback p2) { throw DefHit.deny("WifiService.startDppAsEnrolleeInitiator", "android.permission.NETWORK_SETTINGS"); }
    @Override public void startDppAsEnrolleeResponder(android.os.IBinder p0, java.lang.String p1, int p2, android.net.wifi.IDppCallback p3) { throw DefHit.deny("WifiService.startDppAsEnrolleeResponder", "android.permission.NETWORK_SETTINGS"); }
    @Override public void startRestrictingAutoJoinToSubscriptionId(int p0) { throw DefHit.deny("WifiService.startRestrictingAutoJoinToSubscriptionId", "android.permission.NETWORK_SETTINGS"); }
    @Override public boolean startSoftAp(android.net.wifi.WifiConfiguration p0, java.lang.String p1) { throw DefHit.deny("WifiService.startSoftAp", "android.permission.NETWORK_STACK"); }
    @Override public void startSubscriptionProvisioning(android.net.wifi.hotspot2.OsuProvider p0, android.net.wifi.hotspot2.IProvisioningCallback p1) { throw DefHit.deny("WifiService.startSubscriptionProvisioning", "android.permission.NETWORK_SETTINGS"); }
    @Override public boolean startTetheredHotspot(android.net.wifi.SoftApConfiguration p0, java.lang.String p1) { throw DefHit.deny("WifiService.startTetheredHotspot", "android.permission.NETWORK_STACK"); }
    @Override public void startTetheredHotspotRequest(android.net.TetheringManager.TetheringRequest p0, android.net.wifi.ISoftApCallback p1, java.lang.String p2) { throw DefHit.deny("WifiService.startTetheredHotspotRequest", "android.permission.NETWORK_STACK"); }
    @Override public void startWatchLocalOnlyHotspot(android.net.wifi.ILocalOnlyHotspotCallback p0) { throw DefHit.deny("WifiService.startWatchLocalOnlyHotspot", "android.permission.NETWORK_SETTINGS"); }
    @Override public void stopDppSession() { throw DefHit.deny("WifiService.stopDppSession", "android.permission.NETWORK_SETTINGS"); }
    @Override public void stopLocalOnlyHotspot() { /* 本物と同じ答え */ }
    @Override public void stopRestrictingAutoJoinToSubscriptionId() { throw DefHit.deny("WifiService.stopRestrictingAutoJoinToSubscriptionId", "android.permission.NETWORK_SETTINGS"); }
    @Override public boolean stopSoftAp() { throw DefHit.deny("WifiService.stopSoftAp", "android.permission.NETWORK_STACK"); }
    @Override public void stopWatchLocalOnlyHotspot() { throw DefHit.deny("WifiService.stopWatchLocalOnlyHotspot", "android.permission.NETWORK_SETTINGS"); }
    @Override public void storeCapturedData(int p0, boolean p1, long p2, long p3, android.net.wifi.IIntegerListener p4) { throw DefHit.deny("WifiService.storeCapturedData", "android.permission.WIFI_UPDATE_USABILITY_STATS_SCORE"); }
    @Override public void teardownTwtSession(int p0, android.os.Bundle p1) { throw DefHit.deny("WifiService.teardownTwtSession", "android.permission.MANAGE_WIFI_NETWORK_SELECTION"); }
    @Override public void unregisterCoexCallback(android.net.wifi.ICoexCallback p0) { throw DefHit.deny("WifiService.unregisterCoexCallback", "android.permission.WIFI_ACCESS_COEX_UNSAFE_CHANNELS"); }
    @Override public void unregisterDriverCountryCodeChangedListener(android.net.wifi.IOnWifiDriverCountryCodeChangedListener p0) { /* 本物と同じ答え */ }
    @Override public void unregisterLocalOnlyHotspotSoftApCallback(android.net.wifi.ISoftApCallback p0, android.os.Bundle p1) { DefHit.need("WifiService.unregisterLocalOnlyHotspotSoftApCallback", "android.permission.NEARBY_WIFI_DEVICES");}
    @Override public void unregisterNetworkRequestMatchCallback(android.net.wifi.INetworkRequestMatchCallback p0) { throw DefHit.deny("WifiService.unregisterNetworkRequestMatchCallback", "android.permission.NETWORK_SETTINGS"); }
    @Override public void unregisterScanResultsCallback(android.net.wifi.IScanResultsCallback p0) { DefHit.need("WifiService.unregisterScanResultsCallback", "android.permission.ACCESS_WIFI_STATE");}
    @Override public void unregisterSoftApCallback(android.net.wifi.ISoftApCallback p0) { throw DefHit.deny("WifiService.unregisterSoftApCallback", "android.permission.NETWORK_SETTINGS"); }
    @Override public void unregisterSubsystemRestartCallback(android.net.wifi.ISubsystemRestartCallback p0) { DefHit.need("WifiService.unregisterSubsystemRestartCallback", "android.permission.ACCESS_WIFI_STATE");}
    @Override public void unregisterSuggestionConnectionStatusListener(android.net.wifi.ISuggestionConnectionStatusListener p0, java.lang.String p1) { DefHit.need("WifiService.unregisterSuggestionConnectionStatusListener", "android.permission.ACCESS_WIFI_STATE");}
    @Override public void unregisterTrafficStateCallback(android.net.wifi.ITrafficStateCallback p0) { throw DefHit.deny("WifiService.unregisterTrafficStateCallback", "android.permission.NETWORK_SETTINGS"); }
    @Override public void updateInterfaceIpState(java.lang.String p0, int p1) { throw DefHit.deny("WifiService.updateInterfaceIpState", "android.permission.NETWORK_STACK"); }
    @Override public void updateWifiLockWorkSource(android.os.IBinder p0, android.os.WorkSource p1, java.lang.String p2, android.os.Bundle p3) { throw DefHit.deny("WifiService.updateWifiLockWorkSource", "android.permission.UPDATE_DEVICE_STATS"); }
    @Override public void updateWifiUsabilityScore(int p0, int p1, int p2) { throw DefHit.deny("WifiService.updateWifiUsabilityScore", "android.permission.WIFI_UPDATE_USABILITY_STATS_SCORE"); }
    @Override public boolean validateSoftApConfiguration(android.net.wifi.SoftApConfiguration p0) { throw DefHit.deny("WifiService.validateSoftApConfiguration", "android.permission.NETWORK_SETTINGS"); }
}
