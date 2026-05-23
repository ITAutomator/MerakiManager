<#
Meraki Manager

This script reports or updates Meraki settings

https://github.com/ITAutomator/MerakiManager
https://www.itautomator.com
#>
######################
### Functions
######################
Function Get-Ssids ($apiKey="", $OrgId="", $NetworkId = "", $include_disabled_yesno = "no")
{
    # Usage: $Ssids, $sReturn = Get-Ssids $apikey $OrgId $NetworkId $include_disabled_yesno
    $sReturn = "OK"
    $ssids = $null
    $baseUrl = "https://api.meraki.com/api/v1"
    # Create the header for API calls
    $headers = @{
        "X-Cisco-Meraki-API-Key" = $apiKey
        "Content-Type"           = "application/json"
    }
    # Get all Ssids within the network
    $SsidsUrl = "$baseUrl/networks/$NetworkId/wireless/ssids"
    try {
        $Ssids = Invoke-RestMethod -Method Get -Uri $SsidsUrl -Headers $headers
    } catch {
        $warning = $_
        $bShowErr = $true
        if ($warning.ToString() -like "*endpoint only supports wireless networks*") {$bShowErr = $false}
        if ($bShowErr) {
            $sReturn = "ERR: Could not retrieve ssids for network: $($network.name) Error: $($warning)"
            return @(), $sReturn
        }
    }
    if ($include_disabled_yesno -ne "yes") {
        $ssids = $ssids | Where-Object Enabled -eq $true
    }
    if ($null -eq $ssids) {$ssids = @()}
    $sReturn = "OK: $($Ssids.Count) Ssids found"
    Return $Ssids, $sReturn
} # Get-Ssids
Function Get-Networks ($apiKey="", $OrgId="")
{
    # Usage: $networks, $sReturn = Get-Networks $apikey $OrgId
    $sReturn = "OK"
    $baseUrl = "https://api.meraki.com/api/v1"
    # Create the header for API calls
    $headers = @{
        "X-Cisco-Meraki-API-Key" = $apiKey
        "Content-Type"           = "application/json"
    }
    # Get all networks within the organization
    $networksUrl = "$baseUrl/organizations/$orgId/networks"
    try {
        $networks = Invoke-RestMethod -Method Get -Uri $networksUrl -Headers $headers
    } catch {
        $sReturn = "ERR: Failed to retrieve networks: $($_)"
        return $null, $sReturn
    }
    $sReturn = "OK: $($networks.Count) Networks found"
    Return $networks, $sReturn
} # Get-Networks
Function Get-DnsProfiles ($apiKey="", $OrgId="")
{
    # Returns all local and split DNS profiles within the organization, with an added 'type' property to distinguish them
    # Usage: $DnsProfiles, $sReturn = Get-DnsProfiles $apikey $OrgId
    $sReturn = "OK"
    $baseUrl = "https://api.meraki.com/api/v1"
    # Create the header for API calls
    $headers = @{
        "X-Cisco-Meraki-API-Key" = $apiKey
        "Content-Type"           = "application/json"
    }
    $DnsProfiles = @()
    # Get all local dns profiles within the organization
    $DnsProfilesUrl = "$baseUrl/organizations/$orgId/appliance/dns/local/profiles"
    try {
        $DnsProfilesLocal = Invoke-RestMethod -Method Get -Uri $DnsProfilesUrl -Headers $headers
        $DnsProfiles += $DnsProfilesLocal.items | Select-Object *, @{Name="type";Expression={"local"}} # add a 'type' property to each profile for later use
    } catch {
        $sReturn = "ERR: Failed to retrieve DNS profiles: $($_)"
        return $null, $sReturn
    }
    # Get all split dns profiles within the organization
    $DnsProfilesUrl = "$baseUrl/organizations/$orgId/appliance/dns/split/profiles"
    try {
        $DnsProfilesSplit = Invoke-RestMethod -Method Get -Uri $DnsProfilesUrl -Headers $headers
    } catch {
        $sReturn = "ERR: Failed to retrieve DNS profiles: $($_)"
        $DnsProfiles += $DnsProfilesSplit.items | Select-Object *, @{Name="type";Expression={"split"}} # add a 'type' property to each profile for later use
        return $null, $sReturn
    }
    #
    $sReturn = "OK: $($DnsProfiles.Count) DNS profiles found"
    Return $DnsProfiles, $sReturn
} # Get-DnsProfiles
Function Get-DnsProfilesAssignments ($apiKey="", $OrgId="")
{
    # Returns the Profile / Network assignment pairs for all local and split DNS profiles within the organization
    # Usage: $DnsProfileAssignments, $sReturn = Get-DnsProfilesAssignments $apikey $OrgId
    $sReturn = "OK"
    $baseUrl = "https://api.meraki.com/api/v1"
    # Create the header for API calls
    $headers = @{
        "X-Cisco-Meraki-API-Key" = $apiKey
        "Content-Type"           = "application/json"
    }
    $DnsProfileAssignments = @()
    # Get all local dns profiles within the organization
    $DnsProfilesUrl = "$baseUrl/organizations/$orgId/appliance/dns/local/profiles/assignments"
    try {
        $DnsProfilesLocal = Invoke-RestMethod -Method Get -Uri $DnsProfilesUrl -Headers $headers
        $DnsProfileAssignments += $DnsProfilesLocal.items | 
            Select-Object assignmentId,
            @{Name="profileid";Expression={$_.profile.Id}},
            @{Name="networkid";Expression={$_.network.id}},
            @{Name="type";Expression={"local"}} 
    } catch {
        $sReturn = "ERR: Failed to retrieve DNS profiles: $($_)"
        return $null, $sReturn
    }
    # Get all split dns profiles within the organization
    $DnsProfilesUrl = "$baseUrl/organizations/$orgId/appliance/dns/split/profiles/assignments"
    try {
        $DnsProfilesSplit = Invoke-RestMethod -Method Get -Uri $DnsProfilesUrl -Headers $headers
    } catch {
        $sReturn = "ERR: Failed to retrieve DNS profiles: $($_)"
        $DnsProfileAssignments += $DnsProfilesLocal.items | 
            Select-Object assignmentId,
            @{Name="profileid";Expression={$_.profile.Id}},
            @{Name="networkid";Expression={$_.network.id}},
            @{Name="type";Expression={"split"}} 
        return $null, $sReturn
    }
    #
    $sReturn = "OK: $($DnsProfileAssignments.Count) DNS profile assignments found"
    Return $DnsProfileAssignments, $sReturn
} # Get-DnsProfilesAssignments
Function Get-DnsRecords ($apiKey="", $OrgId="")
{
    # Usage: $DnsRecords, $sReturn = Get-DnsRecords $apikey $OrgId 
    $sReturn = "OK"
    $DnsRecords = $null
    $baseUrl = "https://api.meraki.com/api/v1"
    # Create the header for API calls
    $headers = @{
        "X-Cisco-Meraki-API-Key" = $apiKey
        "Content-Type"           = "application/json"
    }
    # Get all DNS records within the DNS profile
    $DnsRecordsUrl = "$baseUrl/organizations/$($OrgId)/appliance/dns/local/records"
    try {
        $DnsRecords = Invoke-RestMethod -Method Get -Uri $DnsRecordsUrl -Headers $headers
    } catch {
        $warning = $_
        $bShowErr = $true
        if ($bShowErr) {
            $sReturn = "ERR: Could not retrieve DNS records for profile: $($DnsProfileName) Error: $($warning)"
            Return @(), $sReturn
        }
    }
    $DnsReturn = @()
    $DnsReturn += $DnsRecords.items | Select-Object hostname, address, @{Name="profileId";Expression={$_.profile.Id}}, recordId
    $sReturn = "OK: $($DnsReturn.Count) DNS records found"
    Return $DnsReturn, $sReturn
} # Get-DnsRecords
Function Get-Clients ($apiKey="", $NetworkId="", $timespan=2592000)
{
    # Returns all clients seen on the network within the given timespan (default 30 days)
    # Usage: $clients, $sReturn = Get-Clients $apikey $NetworkId
    $sReturn = "OK"
    $baseUrl = "https://api.meraki.com/api/v1"
    $headers = @{
        "X-Cisco-Meraki-API-Key" = $apiKey
        "Content-Type"           = "application/json"
    }
    $allClients = @()
    $perPage = 1000
    $startingAfter = $null
    do {
        $uri = "$baseUrl/networks/$NetworkId/clients?perPage=$perPage&timespan=$timespan"
        if ($startingAfter) { $uri += "&startingAfter=$startingAfter" }
        try {
            $response = Invoke-WebRequest -Method Get -Uri $uri -Headers $headers -UseBasicParsing
            $page = $response.Content | ConvertFrom-Json
            $allClients += $page
            # Check for next page via Link header
            $linkHeader = $response.Headers['Link']
            if ($linkHeader -and $linkHeader -match 'startingAfter=([^&>]+).*rel="next"') {
                $startingAfter = $matches[1]
            } else {
                $startingAfter = $null
            }
        } catch {
            $warning = $_
            $bShowErr = $true
            if ($warning.ToString() -like "*endpoint only supports wireless networks*") { $bShowErr = $false }
            if ($bShowErr) {
                $sReturn = "ERR: Could not retrieve clients for network $NetworkId. Error: $($warning)"
                return @(), $sReturn
            }
            $startingAfter = $null
        }
    } while ($startingAfter)
    $sReturn = "OK: $($allClients.Count) clients found"
    Return $allClients, $sReturn
} # Get-Clients
Function Get-OrgID ($apiKey="",$Organization="")
{
    # Usage: $OrgId, $sReturn = Get-OrgID $apikey $Organization
    $sReturn = "OK"
    $baseUrl = "https://api.meraki.com/api/v1"
    # Create the header for API calls
    $headers = @{
        "X-Cisco-Meraki-API-Key" = $apiKey
        "Content-Type"           = "application/json"
    }
    # Get all orgs for this API key
    $orgsUrl = "$baseUrl/organizations"
    try {
        $orgs = Invoke-RestMethod -Method Get -Uri $orgsUrl -Headers $headers
    } catch {
        $sReturn = "ERR: Failed to retrieve orgid: $($_)"
        return $null, $sReturn
    }
    # Find the Org
    $Org = $orgs | Where-Object Name -eq $Organization
    if (-Not $Org) {
        $sReturn = "ERR: Could not find Org $($Organization) among this APIKey's Orgs: $($orgs.name -join ", ")"
        return $null, $sReturn
    }
    Else {
        $OrgId = $Org.id
        $sReturn = "OK: $($Organization) can be reached at [$($Org.url)]"
    }
    Return $OrgId, $sReturn
} # Get-OrgID
Function APIkeyUpdate ($settings, $csvFile)
{
    # Usage: $settings = APIkeyUpdate $settings $csvFile $api_key_valuename
    Write-Host "Updating the settings file: $(Split-Path $csvFile -Leaf)"
    Write-Host "Meraki Organization name (from Organization > Configure > Settings)"
    $OrgName = PromptForString -Prompt "Organization (type 'exit' to cancel)" -defaultValue $settings.Organization
    if (($OrgName -eq "exit") -or ($OrgName -eq "<Org Name>")) {
        Return "Err: Aborted"
    }
    Write-Host "Meraki API Key (from Account > My Profile > API key)"
    Write-Host "Note: The API key is stored encrypted in the settings file. Only this Windows account can read it."
    $apiKey_str = PromptForString -Prompt "API Key (type 'exit' to cancel)" -defaultValue "<API Key>"
    if (($apiKey_str -eq "exit") -or ($apiKey_str -eq "<API Key>")) {
        Return "Err: Aborted"
    }
    # Save settings
    $settings.Organization = $OrgName
    if ($apiKey_str -ne "<API Key>") { # only update if something was typed
        $settings.$api_key_valuename = EncryptString $apiKey_str # encrypt the API key (only this Windows account can read it)
    }
    $retVal = CSVSettingsSave $settings $csvFile
    Return "OK"
} # APIkeyUpdate
######################
## Main Procedure
######################
###
## To enable scrips, Run powershell 'as admin' then type
## Set-ExecutionPolicy Unrestricted
###
### Main function header - Put ITAutomator.psm1 in same folder as script
$scriptFullname = $PSCommandPath ; if (!($scriptFullname)) {$scriptFullname =$MyInvocation.InvocationName }
$scriptDir      = Split-Path -Path $scriptFullname -Parent
$scriptName     = Split-Path -Path $scriptFullname -Leaf
$scriptBase     = $scriptName.Substring(0, $scriptName.LastIndexOf('.'))
$scriptVer      = "v"+(Get-Item $scriptFullname).LastWriteTime.ToString("yyyy-MM-dd")
$psm1="$($scriptDir)\ITAutomator.psm1";if ((Test-Path $psm1)) {Import-Module $psm1 -Force} else {write-output "Err 99: Couldn't find '$(Split-Path $psm1 -Leaf)'";Start-Sleep -Seconds 10;Exit(99)}
# Get-Command -module ITAutomator  ##Shows a list of available functions
#region Transcript Open
$Transcript = [System.IO.Path]::GetTempFileName()               
Start-Transcript -path $Transcript | Out-Null
#endregion Transcript Open
######################
Write-Host "-----------------------------------------------------------------------------"
Write-Host "$($scriptName) $($scriptVer)       User:$($env:computername)\$($env:username) PSver:$($PSVersionTable.PSVersion.Major).$($PSVersionTable.PSVersion.Minor)"
Write-Host ""
Write-Host "This script reports or updates wifi settings across multiple Meraki networks"
Write-Host ""
# Load settings
$csvFile = "$($scriptDir)\$($scriptBase) Settings.csv"
$settings = CSVSettingsLoad $csvFile
Write-Host "Settings file: $(split-path $csvFile -Leaf)"
# Defaults
$baseUrl = "https://api.meraki.com/api/v1"
$settings_updated = $false
$api_key_valuename = "apikey_secure_$($env:COMPUTERNAME)\$($env:USERNAME)"
if ($null -eq $settings.Organization) {$settings.Organization = "<Enter Org Name>"; $settings_updated = $true}
if ($null -eq $settings.$api_key_valuename)      {$settings.$api_key_valuename      = "<enter_api_key>"; $settings_updated = $true}
if ($null -eq $settings.current_dns_profile)      {$settings.current_dns_profile      = "<None>"; $settings_updated = $true}
if ($settings_updated) {$retVal = CSVSettingsSave $settings $csvFile; Write-Host "Initialized - $($retVal)"}
try {
    $apiKey = Decryptstring $settings.$api_key_valuename
}
catch {
    $apikey = $null
}
Do { # action
    $UpdateChoice = ""
    Write-Host "--------------- Main Menu ------------------"
    Write-Host "[A] Adjust Apikey and Organization name. Api_key: " -NoNewline
    try {Write-host "$($apiKey.Substring(0,5))*****" -ForegroundColor Green -NoNewline} Catch {Write-host "Not set" -ForegroundColor Yellow -NoNewline}
    Write-Host " Org: " -NoNewline
    Write-host $settings.Organization -ForegroundColor Green
    Write-Host "[W] Wifi Management"
    Write-Host "[D] DNS Management"
    Write-Host "[R] Reports"
    Write-Host "[X] Exit"
    Write-Host "-------------------------------------------------------"
    $choice = PromptForString "Choice [blank to exit]"
    if (($choice -eq "") -or ($choice -eq "X")) {
        Break
    } # Exit
    if ($choice -eq "D")
    { # DNS Profiles submenu
        $update_dns_profiles = $true
        $show_dns_instruction = $true
        Do { # action
            if ($show_dns_instruction)
            { # show instruction
                $show_dns_instruction = $false
                Write-Host "--------------- DNS Profiles ---------------"
                Write-Host "- Meraki networks have a built-in DNS table but it is limited to 255 A records and is only manageable via API."
                Write-Host "- More info: https://documentation.meraki.com/SASE_and_SD-WAN/MX/Operate_and_Maintain/How-Tos/Local_DNS_Service_on_MX"
                Write-Host ""
                Write-Host "Use this menu to manage DNS via CSV file updates"
                Write-Host "- DNS records are added to named DNS Profiles"
                Write-Host "- DNS Profiles can be assigned to networks."
                Write-Host "- A network can have only 1 DNS profile. DNS profiles can be assigned to multiple networks."
                Write-Host "- To activate DNS, ensure the Meraki is listed as the DNS server in network or DHCP settings."
                Write-Host ""
            } # show instructions
            if ($update_dns_profiles)
            { # gather dns profile info
                Write-Host "Reading DNS profile information from Meraki Dashboard..." -ForegroundColor Green
                $update_dns_profiles = $false
                # Orgid
                $OrgId, $sReturn = Get-OrgID $apiKey $settings.Organization
                Write-Host $sReturn
                if ($sReturn.StartsWith("ERR")) {PressEnterToContinue;Continue}
                # Networks
                $networks, $sReturn = Get-Networks $apiKey $OrgId
                Write-Host $sReturn
                if ($sReturn.StartsWith("ERR")) {PressEnterToContinue;Continue}
                # DNS Profiles
                $DnsProfiles, $sReturn = Get-DnsProfiles $apiKey $OrgId
                Write-Host $sReturn
                if ($sReturn.StartsWith("ERR")) {PressEnterToContinue;Continue}
                # DnsProfilesAssignments
                $DnsProfileAssignments, $sReturn = Get-DnsProfilesAssignments $apiKey $OrgId
                Write-Host $sReturn
                if ($sReturn.StartsWith("ERR")) {PressEnterToContinue;Continue}
                # DnsRecords
                $DnsRecords, $sReturn = Get-DnsRecords $apiKey $OrgId
                Write-Host $sReturn
                if ($sReturn.StartsWith("ERR")) {PressEnterToContinue;Continue}
                # Create export objects
                $date = get-date -format "yyyy-MM-dd_HH-mm-ss"
                $DnsProfilesAndNetworks = @()
                ForEach ($dnsProfile in $DnsProfiles) {
                    $DnsProfilesAndNetworks += [pscustomobject]@{
                        DateSnap = $date
                        Organization  = $settings.Organization
                        NetworkName   = "<DNSProfile able to be assigned to a network>"
                        DnsProfileName = $dnsProfile.name
                        NetworkID   = "<DNSProfile able to be assigned to a network>"
                        DnsProfileType = $dnsProfile.type
                        DnsProfileId = $dnsProfile.profileId
                        assignmentId = ""
                    } # object
                } # dnsProfiles
                ForEach ($network in $networks) {
                    $DnsProfileId = $DnsProfileAssignments | Where-Object networkId -eq $networkId | Select-Object -ExpandProperty profileId -First 1
                    if ($null -ne $DnsProfileId) {
                        $DnsProfile = $DnsProfiles | Where-Object profileId -eq $DnsProfileId | Select-Object -First 1
                        if ($DnsProfile) {
                            $ProfileName = $DnsProfile.name
                            $ProfileType = $DnsProfile.type
                            $ProfileId   = $DnsProfile.profileId
                            $AssignmentId = $DnsProfiDnsProfileId.assignmentId
                        } else {
                            $ProfileName = "Unknown Profile ID: $DnsProfileId"
                            $ProfileType = "Unknown"
                            $ProfileId   = ""
                            $AssignmentId = ""
                        }
                    } else {
                        $ProfileName = "<none>"
                        $ProfileType = ""
                        $ProfileId   = "<none>"
                        $AssignmentId = "<none>"
                    }
                    $DnsProfilesAndNetworks += [pscustomobject]@{
                        DateSnap = $date
                        Organization  = $settings.Organization
                        NetworkName   = $network.name
                        DnsProfileName = $ProfileName
                        NetworkID      = $networkId
                        DnsProfileType = $ProfileType
                        DnsProfileId   = $ProfileId
                        AssignmentId   = $AssignmentId
                    } # object
                } # networks
            } # gather dns profile info
            # updates file path
            $csv_DnsProfiles = (Get-ChildItem -Recurse -Path $scriptDir -Filter "DnsProfiles_*.csv" -File | Sort-Object LastWriteTime -Descending | Select-Object -First 1).FullName
            $csv_DnsRecords = (Get-ChildItem -Recurse -Path $scriptDir -Filter "DNSRecords_*.csv" -File | Sort-Object LastWriteTime -Descending | Select-Object -First 1).FullName
            # current dns profile info
            $current_dns_profile = $settings.current_dns_profile
            $current_dns_profile_type = "<None>"
            if ($current_dns_profile -ne "<None>")
            { # Saved settings info
                $current_dns_profile_type = $DnsProfiles | Where-Object name -eq $current_dns_profile | Select-Object -First 1 | Select-Object -ExpandProperty type
                if (-not $current_dns_profile_type) {
                    Write-Host "Warning: Current DNS profile '$($current_dns_profile)' not found in this Org" -ForegroundColor Yellow
                    $current_dns_profile = "<None>"
                    $current_dns_profile_type = "<None>"
                    $settings.current_dns_profile = "<None>"
                    # Save settings
                    $retVal = CSVSettingsSave $settings $csvFile
                    $update_dns_profiles = $true
                } # not found
            } # Saved settings info
            Write-Host "----- DNS Profiles: " -NoNewline
            Write-Host $DnsProfiles.Count -ForegroundColor Green
            Write-Host "[S] Select from this Org's DNS profiles. Selected: " -NoNewline
            Write-Host $settings.current_dns_profile -ForegroundColor Green -NoNewline
            Write-Host " Type: " -NoNewline
            Write-Host $current_dns_profile_type -ForegroundColor Green
            Write-Host "[C] Create a named DNS Profile (of type Local or Split)"
            Write-Host "[R] Remove this DNS profile and all its records and network assignments"
            Write-Host "[N] List this Org's Networks and their DNS Profile assignments (to DnsProfiles folder CSV)"
            Write-Host "[P] Update Network DNS Profile assignments based on CSV file: " -NoNewline
            if ($null -eq $csv_DnsProfiles) {
                Write-Host "No CSV file found" -ForegroundColor Yellow
            } else {
                Write-Host (Split-Path $csv_DnsProfiles -Leaf) -ForegroundColor Green
            }
            Write-Host "---- DNS Records: " -NoNewline
            Write-Host $DnsRecords.Count -ForegroundColor Green
            Write-Host "[L] List this Org's DNS Records (to DNSRecords folder CSV)"
            Write-Host "[U] Update DNS records according to CSV: " -NoNewline
            if ($null -eq $csv_DnsRecords) {
                Write-Host "No CSV file found" -ForegroundColor Yellow
            } else {
                Write-Host (Split-Path $csv_DnsRecords -Leaf) -ForegroundColor Green
            }
            Write-Host "[X] Exit to main menu"
            Write-Host "-------------------------------------------------------"
            $choice = PromptForString "Choice [blank to exit]"
            if (($choice -eq "") -or ($choice -eq "X")) {
                Break
            } # Exit
            if ($choice -eq "P")
            { # Update DNS settings based on the most recent CSV file
                if ($null -eq $csv_DnsProfiles) {
                    Write-Host "No CSV file found. Please export to CSV, edit it, then select update." -ForegroundColor Yellow
                    PressEnterToContinue
                } 
                else
                { # CSV found
                    #region: Header and OrgID
                    $headers = @{
                        "X-Cisco-Meraki-API-Key" = $apiKey
                        "Content-Type"           = "application/json"
                    }
                    $OrgId, $sReturn = Get-OrgID $apiKey $settings.Organization
                    Write-Host $sReturn -ForegroundColor Green
                    if ($sReturn.StartsWith("ERR")) {PressEnterToContinue;Continue}
                    #endregion: Header and OrgID
                    # Import the CSV and loop through each line and apply changes
                    $csvData = Import-Csv -Path $csv_DnsRecords
                    $i_total = $csvData.Count
                    $i = 0
                    foreach ($line in $csvData) {
                        $i += 1
                        Write-Host "$($i) of $($i_total): Network: $($line.NetworkName) Profile: $($line.DnsProfileName) " -NoNewline
                        if ($line.NetworkName -eq "<DNSProfile able to be assigned to a network>") {
                            Write-Host "OK: Skipping line (template)" -ForegroundColor Green
                        }
                        elseif ($line.DnsProfileName -eq "<none>")
                        { # remove profile
                            #DateSnap,Organization,NetworkName,DnsProfileName
                            $DnsProfileAndNetwork = $DnsProfilesAndNetworks | Where-Object NetworkName -eq $line.NetworkName | Select-Object -First 1
                            if (-not $DnsProfileAndNetwork) {
                                Write-Host "OK: No such network so nothing to clear: $($line.NetworkName)." -ForegroundColor Green
                            } # no such network
                            else
                            { # check network to remove profile
                                if ($DnsProfileAndNetwork.DnsProfileName -eq "<none>") {
                                    Write-Host "OK: already <none>." -ForegroundColor Green
                                } # already <none>
                                else {
                                    # unassign any profile from this network
                                    $ActionUrl = "$baseUrl/organizations/$($orgId)/appliance/dns/$($DnsProfileAndNetwork.DnsProfileType)/profiles/assignments/bulkDelete"
                                    $payload = @{
                                        assignmentId = @($DnsProfileAndNetwork.assignmentId)
                                    }
                                    try {
                                        $results = Invoke-RestMethod -Uri $ActionUrl -Headers $headers -Method Post -Body ($payload | ConvertTo-Json)
                                        Write-Host "OK: Cleared DNS profile from network: $($line.NetworkName)" -ForegroundColor Green
                                    } catch {
                                        $warning = $_
                                        Write-Host "ERR: Failed to clear DNS profile from network: $($line.NetworkName). Error: $($warning.ToString() -replace '\\u0027', [char]39)" -ForegroundColor Yellow
                                    }
                                } # must be cleared
                            } # check network to remove profile
                        } # remove profile
                        else
                        { # assign the specified profile to this network
                            # find the profile ID
                            $DnsProfile = @($DnsProfiles | Where-Object name -eq $line.DnsProfileName)
                            if ($DnsProfile.Count -gt 1) { # many found
                                Write-Host "ERR: Multiple profiles found with name: $($line.DnsProfileName). Skipping line." -ForegroundColor Yellow
                            }
                            elseif ($DnsProfile.Count -eq 0) { # none found
                                Write-Host "ERR: No profile found with name: $($line.DnsProfileName). Skipping line." -ForegroundColor Yellow
                            }
                            else
                            { # single profile found
                                $DnsProfile = $DnsProfile[0] # get the single profile that was found
                                if ($DnsProfile.name -eq $line.DnsProfileName) {
                                    Write-Host "OK: Profile already assigned to $($line.DnsProfileName)." -ForegroundColor Green
                                    Continue
                                }
                                # unassign any profile from this network
                                $ProfileCleared = $true
                                $DnsProfileAndNetwork = $DnsProfilesAndNetworks | Where-Object NetworkName -eq $line.NetworkName | Select-Object -First 1
                                if ($DnsProfileAndNetwork.DnsProfileName -ne "<none>")
                                { # must be cleared
                                    Write-Host "... Clearing existing profile [$($DnsProfileAndNetwork.DnsProfileName)] from network..." -NoNewline
                                    # unassign any profile from this network
                                    $ActionUrl = "$baseUrl/organizations/$($orgId)/appliance/dns/$($DnsProfileAndNetwork.DnsProfileType)/profiles/assignments/bulkDelete"
                                    $payload = @{
                                        assignmentId = @($DnsProfileAndNetwork.assignmentId)
                                    }
                                    try {
                                        $results = Invoke-RestMethod -Uri $ActionUrl -Headers $headers -Method Post -Body ($payload | ConvertTo-Json)
                                        Write-Host "OK: Cleared DNS profile from network: $($line.NetworkName) ... " -ForegroundColor Green -NoNewline
                                        
                                    } catch {
                                        $warning = $_
                                        Write-Host "ERR: Failed to clear DNS profile from network: $($line.NetworkName). Error: $($warning.ToString() -replace '\\u0027', [char]39)" -ForegroundColor Yellow
                                        $ProfileCleared = $false
                                    }
                                } # must be cleared
                                if ($ProfileCleared)
                                { # Network ready for new profile
                                    $ActionUrl = "$baseUrl/organizations/$($orgId)/appliance/dns/$($DnsProfile.type)/profiles/assignments/bulkCreate"
                                    $payload = @{
                                        items = @(
                                            @{
                                                network = @{ id = $DnsProfileAndNetwork.NetworkID }
                                                profile = @{ id = $DnsProfile.profileId }
                                            }
                                        )
                                    }
                                    try { # bulkCreate
                                        $results = Invoke-RestMethod -Uri $ActionUrl -Headers $headers -Method Post -Body ($payload | ConvertTo-Json -Depth 3)
                                        Write-Host "OK: Assigned DNS profile to network: $($line.NetworkName)" -ForegroundColor Yellow
                                    } catch {
                                        $warning = $_
                                        Write-Host "ERR: Failed to assign DNS profile [$($line.DnsProfileName)] to network [$($line.NetworkName)]. Error: $($warning.ToString() -replace '\\u0027', [char]39)" -ForegroundColor Yellow
                                    } # bulkCreate
                                } # Network ready for new profile
                            } # single profile found
                        } # assign the specified profile to this network
                    } # each line in CSV
                } # CSV found
            } # Update DNS settings based on the most recent CSV file
            if ($choice -eq "S")
            { # Select from this org's local and split DNS profiles
                if ($DnsProfiles.Count -eq 0) {
                    Write-Host "No named DNS profiles found in this Org. Create one using the [C] option first." -ForegroundColor Yellow
                    PressEnterToContinue
                    Continue
                }
                $choice = ChooseFromList $DnsProfiles.name -Showmenu $true -title "Select a DNS profile to assign to the current_dns_profile setting. Current selection is [$($settings.current_dns_profile)]"
                if ($choice -eq -1) {
                    Write-Host "Nothing selected"}
                Else {
                    $choice -=1
                    $selectedProfile = $DnsProfiles[$choice]
                    $settings.current_dns_profile = $selectedProfile.name
                }
                # Save settings
                $retVal = CSVSettingsSave $settings $csvFile
            } # Select from this org's local and split DNS profiles
            if ($choice -eq "N")
            { # List this Org's networks and their DNS Profile assignments (to DnsProfiles folder CSV)
                $ExportCSVPath = "$($scriptDir)\DnsProfiles\DnsProfiles_$($date).csv"
                FolderCreate (Split-Path $ExportCSVPath -Parent)
                $DnsProfilesAndNetworks | Sort-Object Organization,NetworkName | Select-Object DateSnap,Organization,NetworkName,DnsProfileName |Export-Csv -Path $ExportCSVPath -Encoding utf8 -NoTypeInformation
                If (askForChoice "Exported to: $(split-path $ExportCSVPath -leaf). Open CSV for editing now?") {
                    Start-Process $ExportCSVPath
                    PressEnterToContinue "Copy the DnsProfileName to appropriate networks. Press Enter when done. Then use [U] update to apply the changes to the Org."
                }
            } # List this Org's networks and their DNS Profile assignments (to DnsProfiles folder CSV)
            if ($choice -eq "C")
            { # Create a named DNS Profile of type Local or Split
                # ask for profile type
                $profileType = AskForChoice "Select DNS profile type to create" -Choices @("&Local","&Split") -DefaultChoice 0 -ReturnString
                # ask for profile name
                $profileName = PromptForString "Enter a name for the new DNS profile (type 'exit' to cancel)"
                if (($profileName -eq "exit") -or ($profileName -eq "")) {
                    Continue
                }
                if ($profileType -eq "Local")
                { # Local
                    $uri = "$baseUrl/organizations/$OrgId/appliance/dns/local/profiles"
                    $payload = @{
                        name = $profileName
                    }
                } # Local
                else
                { # Split
                    # get hostnames and nameservers
                    $hostnames = PromptForString "Enter hostnames (eg *.test1.com or 'exit' to cancel, split multiple with commas)"
                    if (($hostnames -eq "exit") -or ($hostnames -eq "")) {
                        Continue
                    }
                    $nameservers = PromptForString "Enter DNS server IP (eg 192.168.1.1 or 'exit' to cancel)"
                    if (($nameservers -eq "exit") -or ($nameservers -eq "")) {
                        Continue
                    }
                    $uri = "$baseUrl/organizations/$OrgId/appliance/dns/split/profiles"
                    $payload = @{
                        name = $profileName
                        hostnames = ($hostnames -split ",") | ForEach-Object { $_.Trim() }
                        nameservers = ($nameservers -split ",") | ForEach-Object { $_.Trim() }
                    }
                } # Split
                #region: Header and OrgID
                $headers = @{
                    "X-Cisco-Meraki-API-Key" = $apiKey
                    "Content-Type"           = "application/json"
                }
                $OrgId, $sReturn = Get-OrgID $apiKey $settings.Organization
                Write-Host $sReturn -ForegroundColor Green
                if ($sReturn.StartsWith("ERR")) {PressEnterToContinue;Continue}
                #endregion: Header and OrgID
                try {
                    $results = Invoke-RestMethod -Uri $uri -Headers $headers -Method Post -Body ($payload | ConvertTo-Json)
                    Write-Host "OK: Created DNS profile [$($results.name)] of type [$($profileType)] with ID: $($results.profileId)"  -ForegroundColor Green
                } catch {
                    $warning = $_
                    Write-Host "ERR: $($warning.ToString() -replace '\\u0027', [char]39)" -ForegroundColor Yellow
                    PressEnterToContinue
                }
            } # Create a named DNS Profile of type Local or Split
            if ($choice -eq "U")
            { # Update DNS records based on CSV file
                if ($null -eq $csv_update_file) {
                    Write-Host "ERR: No CSV file found. Use [L] to export one first." -ForegroundColor Yellow
                    PressEnterToContinue
                }
                else 
                { # CSV found
                    #region: Header and OrgID
                    $headers = @{
                        "X-Cisco-Meraki-API-Key" = $apiKey
                        "Content-Type"           = "application/json"
                    }
                    $OrgId, $sReturn = Get-OrgID $apiKey $settings.Organization
                    Write-Host $sReturn -ForegroundColor Green
                    if ($sReturn.StartsWith("ERR")) {PressEnterToContinue;Continue}
                    #endregion: Header and OrgID
                    # Load CSV, skip sample/header rows
                    $CsvLines = @(Import-Csv $csv_update_file | Where-Object { $_.DnsHostname -notlike "Sample:*" })
                    # Get current records for all profiles
                    $DnsRecords, $sReturn = Get-DnsRecords $apiKey $OrgId
                    Write-Host $sReturn
                    if ($sReturn.StartsWith("ERR")) { PressEnterToContinue; Continue }
                    Write-Host "CSV rows: $($CsvLines.Count)  Existing records: $($DnsRecords.Count)"
                    # --- Pass 1: Add records from CSV that don't exist yet ---
                    $Added = 0; $Skipped = 0; $Index = 0
                    ForEach ($line in $CsvLines)
                    { # line in CSV
                        $index += 1
                        Write-Host "$($index) of $($CsvLines.Count): [$($line.DnsProfileName)] $($line.DnsHostname) $($line.DnsAddress) " -NoNewline
                        $ProfileId = $DnsProfiles | Where-Object name -eq $line.DnsProfileName | Select-Object -First 1 | Select-Object -ExpandProperty profileId
                        if (-not $ProfileId) {
                            Write-Host "ERR: No profile found with name: $($line.DnsProfileName). Skipping line." -ForegroundColor Yellow
                            continue
                        }
                        $exists = $DnsRecords | Where-Object { $_.profileId -eq $ProfileId -and $_.hostname -eq $line.DnsHostname -and $_.address -eq $line.DnsAddress }
                        if ($exists) {
                            Write-Host "OK: Already exists" -ForegroundColor Green
                            $Skipped++
                        } else {
                            $ActionUrl = "$baseUrl/organizations/$OrgId/appliance/dns/local/records"
                            $payload = @{
                                hostname = $line.DnsHostname
                                address  = $line.DnsAddress
                                profile  = @{ id = $ProfileId }
                            }
                            try {
                                $results = Invoke-RestMethod -Uri $ActionUrl -Headers $headers -Method Post -Body ($payload | ConvertTo-Json -Depth 3)
                                Write-Host "OK: Added" -ForegroundColor Yellow
                                $Added++
                            } catch {
                                $warning = $_
                                Write-Host "ERR: Failed to add $($line.DnsHostname): $($warning.ToString() -replace '\\u0027', [char]39)" -ForegroundColor Yellow
                            }
                        }
                    } # line in CSV
                    # --- Pass 2: Delete records not present in CSV ---
                    $Deleted = 0
                    ForEach ($DNSrecord in $DnsRecords) {
                        $DnsProfileName = $DnsProfiles | Where-Object profileId -eq $DNSrecord.profileId | Select-Object -First 1 | Select-Object -ExpandProperty name
                        $inCsv = $CsvLines | Where-Object { $_.DnsProfileName -eq $DnsProfileName -and $_.DnsHostname -eq $DNSrecord.hostname -and $_.DnsAddress -eq $DNSrecord.address }
                        if (-not $inCsv) {
                            $ActionUrl = "$baseUrl/organizations/$OrgId/appliance/dns/local/records/$($DNSrecord.recordId)"
                            try {
                                $results = Invoke-RestMethod -Uri $ActionUrl -Headers $headers -Method Delete
                                Write-Host "OK: Deleted delisted record: [$($DnsProfileName)] $($DNSrecord.hostname) $($DNSrecord.address)" -ForegroundColor Green
                                $Deleted++
                            } catch {
                                $warning = $_
                                Write-Host "ERR: Failed to delete $($DNSrecord.hostname): $($warning.ToString() -replace '\\u0027', [char]39)" -ForegroundColor Yellow
                            }
                        }
                    }
                    Write-Host "Done. Added: $Added  Skipped: $Skipped  Deleted: $Deleted" -ForegroundColor Cyan
                    PressEnterToContinue
                } # CSV found
            } # Update DNS records based on CSV file
            if ($choice -eq "L")
            { # List this Org's DNS Records (to DNSRecords folder CSV)
                # DNS Records
                $DnsRecords, $sReturn = Get-DnsRecords $apiKey $OrgId
                Write-Host $sReturn
                if ($sReturn.StartsWith("ERR")) {PressEnterToContinue;Continue}
                # Create export objects
                $date = get-date -format "yyyy-MM-dd_HH-mm-ss"
                $objExport = @()
                # Create sample entries
                ForEach ($DnsProfile in $DnsProfiles) {
                    $objExport += [pscustomobject]@{
                        DateSnap = $date
                        Organization  = $settings.Organization
                        DnsHostname    = "Sample: hostname.com"
                        DnsAddress     = "Sample: 10.1.1.0"
                        DnsProfileName = $DnsProfile.name
                        DnsProfileId   = $DnsProfile.profileId
                    } # object
                } # dnsProfile
                ForEach ($DnsRecord in $DnsRecords) {
                    $ProfileName = $DnsProfiles | Where-Object profileId -eq $DnsRecord.profileId | Select-Object -First 1 | Select-Object -ExpandProperty name
                    $objExport += [pscustomobject]@{
                        DateSnap = $date
                        Organization  = $settings.Organization
                        DnsHostname    = $DnsRecord.hostname
                        DnsAddress     = $DnsRecord.address
                        DnsProfileName = $ProfileName
                        DnsProfileId   = $DnsRecord.profileId
                    } # object
                } # dnsRecords
                $ExportCSVPath = "$($scriptDir)\DnsRecords\DnsRecords_$($date).csv"
                FolderCreate (Split-Path $ExportCSVPath -Parent)
                $objExport | Sort-Object Organization,NetworkName | Select-Object DateSnap, Organization, DnsProfileName, DnsHostname, DnsAddress | Export-Csv -Path $ExportCSVPath -Encoding utf8 -NoTypeInformation
                If (askForChoice "Exported to: $(split-path $ExportCSVPath -leaf). Open CSV for editing now?") {
                    Start-Process $ExportCSVPath
                    PressEnterToContinue "Add lines with hostnames and addresses as needed. Press Enter when done. Then use [U] update to apply the changes to the Org."
                }
            } # List this Org's DNS Records (to DNSRecords folder CSV)
            if ($choice -eq "R")
            { # Remove this DNS profile and all its records and network assignments
                $DnsProfile = $DnsProfiles | Where-Object name -eq $settings.current_dns_profile | Select-Object -First 1
                if (-not $DnsProfile) {
                    Write-Host "ERR: No profile found with name: $($settings.current_dns_profile). Cannot remove." -ForegroundColor Yellow
                    PressEnterToContinue
                }
                else 
                { # profile found to remove
                    # Get current records for all profiles
                    $DnsRecords, $sReturn = Get-DnsRecords $apiKey $OrgId
                    $DnsProfileId = $DnsProfile.profileId
                    Write-host "DNS Profile: " -noNewline
                    Write-host "$($DnsProfile.name) ($($DnsProfile.type))" -ForegroundColor Green
                    $DnsProfileAssignmentsForProfile = $DnsProfileAssignments | Where-Object profileId -eq $DnsProfile.profileId
                    Write-Host "Network assignments for this profile: $($DnsProfileAssignmentsForProfile.Count)"
                    $DnsReordsForProfile = $DnsRecords | Where-Object { $_.profileId -eq $DnsProfile.profileId }
                    Write-Host "Records for this profile: $($DnsReordsForProfile.Count)"
                    if (AskForChoice "Are you sure you want to delete this DNS profile and all its records and network assignments?")
                    { # Confirm delete
                        # Unassign this profile from any networks
                        if ($DnsProfileAssignmentsForProfile.Count -gt 0) {
                            Write-Host "Clearing DNS profile from $($DnsProfileAssignmentsForProfile.Count) assigned networks... " -NoNewline
                            $ActionUrl = "$baseUrl/organizations/$OrgId/appliance/dns/$($DnsProfile.type)/profiles/assignments/bulkDelete"
                            $payload = @{
                                items = @($DnsProfileAssignmentsForProfile | ForEach-Object { @{ assignmentId = $_.assignmentId } })
                            }
                            try {
                                $results = Invoke-RestMethod -Uri $ActionUrl -Headers $headers -Method Post -Body ($payload | ConvertTo-Json -Depth 3)
                                Write-Host "OK: Cleared"  -ForegroundColor Green
                            } catch {
                                $warning = $_
                                Write-Host "ERR: Failed. Error: $($warning.ToString() -replace '\\u0027', [char]39)" -ForegroundColor Yellow
                            }
                        } # Unassign this profile from any networks
                        # # Delete records for this profile
                        # $index = 0
                        # ForEach ($DnsRecord in $DnsReordsForProfile) {
                        #     $index += 1
                        #     Write-Host "Deleting record $($index) of $($DnsReordsForProfile.Count): $($DnsRecord.hostname) $($DnsRecord.address) " -NoNewline   
                        #     $ActionUrl = "$baseUrl/organizations/$OrgId/appliance/dns/local/records/$($DnsRecord.recordId)"
                        #     try {
                        #         $results = Invoke-RestMethod -Uri $ActionUrl -Headers $headers -Method Delete
                        #         Write-Host "OK: Deleted DNS record"  -ForegroundColor Green
                        #     } catch {
                        #         $warning = $_
                        #         Write-Host "ERR: Failed to delete DNS record: $($DnsRecord.hostname) $($DnsRecord.address). Error: $($warning.ToString() -replace '\\u0027', [char]39)" -ForegroundColor Yellow
                        #     }
                        # } # Delete records for this profile
                        # Delete the profile
                        $ActionUrl = "$baseUrl/organizations/$OrgId/appliance/dns/$($DnsProfile.type)/profiles/$($DnsProfile.profileId)"
                        try {
                            $results = Invoke-RestMethod -Uri $ActionUrl -Headers $headers -Method Delete
                            Write-Host "OK: Deleted DNS profile: $($settings.current_dns_profile)"  -ForegroundColor Green
                            # Clear current_dns_profile setting since it no longer exists
                            $settings.current_dns_profile = "<None>"
                            $current_dns_profile_type = "<None>"
                            # Save settings
                            $retVal = CSVSettingsSave $settings $csvFile
                        } catch {
                            $warning = $_
                            Write-Host "ERR: Failed to delete DNS profile: $($settings.current_dns_profile). Error: $($warning.ToString() -replace '\\u0027', [char]39)" -ForegroundColor Yellow
                            PressEnterToContinue
                        }
                    } # Confirm delete
                } # profile found to remove
            } # Remove this DNS profile and all its records and network assignments
<#             if ($choice -eq "XXX")
                { # DNS Profile submenu
                    Do { # action
                        $csv_update_file = (Get-ChildItem -Recurse -Path $scriptDir -Filter "DNSRecords_*.csv" -File | Sort-Object LastWriteTime -Descending | Select-Object -First 1).FullName
                        Write-Host "--------------- DNS Records ---------------"
                        Write-Host "Selected DNS Profile: " -NoNewline
                        Write-Host $settings.current_dns_profile -NoNewline -ForegroundColor Green
                        Write-Host " Type: " -NoNewline
                        Write-Host $current_dns_profile_type -ForegroundColor Green
                        Write-Host "[R] Remove this DNS profile and all its records and network assignments"
                        Write-Host "[L] List this Org's DNS Records (to DNSRecords folder CSV)"
                        Write-Host "[U] Update DNS records according to CSV: " -NoNewline
                        if ($null -eq $csv_update_file) {
                            Write-Host "No CSV file found" -ForegroundColor Yellow
                        } else {
                            Write-Host (Split-Path $csv_update_file -Leaf) -ForegroundColor Green
                        }
                        Write-Host "[X] Exit to main menu"
                        Write-Host "-------------------------------------------------------"
                        $choice = PromptForString "Choice [blank to exit]"
                        if (($choice -eq "") -or ($choice -eq "X")) {
                            Break
                        } # Exit
                        # Done with menu choice
                        Write-Host "Done"
                        Start-sleep 2
                    } While ($true) # loop until Break 
                } # DNS Profile submenu #>
            # Done with menu choice
            Write-Host "Done"
            Start-sleep 2
        } While ($true) # loop until Break 
    } # DNS Profiles submenu
    if ($choice -eq "W")
    { # Wifi management submenu
        Do { # action
            $csv_update_file = (Get-ChildItem -Recurse -Path $scriptDir -Filter "WifiSsids_*.csv" -File | Sort-Object LastWriteTime -Descending | Select-Object -First 1).FullName
            Write-Host "--------------- Wifi Management ---------------"
            Write-Host "[R] Report all Wifi settings to a new CSV file"
            Write-Host "[U] Update Wifi settings based on the most recent CSV file: " -NoNewline
            if ($null -eq $csv_update_file) {
                Write-Host "No CSV file found" -ForegroundColor Yellow
            } else {
                Write-Host (Split-Path $csv_update_file -Leaf) -ForegroundColor Green
            }
            Write-Host "[X] Exit to main menu"
            Write-Host "-------------------------------------------------------"
            $choice = PromptForString "Choice [blank to exit]"
            if (($choice -eq "") -or ($choice -eq "X")) {
                Break
            } # Exit
            if ($choice -eq "R")
            { # report
                $include_disabled_yesno = AskForChoice "Include disabled SSIDs (all 15 slots will be listed)" -Choices @("&Yes","&No") -DefaultChoice 1 -ReturnString
                # Orgid
                $OrgId, $sReturn = Get-OrgID $apiKey $settings.Organization
                Write-Host $sReturn
                if ($sReturn.StartsWith("ERR")) {PressEnterToContinue;Continue}
                # Networks
                $networks, $sReturn = Get-Networks $apiKey $OrgId
                Write-Host $sReturn
                if ($sReturn.StartsWith("ERR")) {PressEnterToContinue;Continue}
                # ssids
                $datesnap = get-date -format d
                $date = get-date -format "yyyy-MM-dd_HH-mm-ss"
                $objSSids = @()
                # Loop through each network 
                $i_count = $networks.Count
                $i = 0
                ForEach ($network in $networks) {
                    $i += 1
                    $NetworkId = $network.id
                    $NetworkName = $network.name
                    Write-Host " Network $($i) of $($i_count): $($NetworkName) (ID: $($NetworkId))" -NoNewline
                    # ssids (wifis)
                    $Ssids, $sReturn = Get-Ssids $apikey $OrgId $NetworkId $include_disabled_yesno
                    Write-Host "    $($sReturn)"
                    if ($sReturn.StartsWith("ERR")) {PressEnterToContinue;Continue}
                    ForEach ($ssid in $ssids)
                    { # ssids
                        $objSSids += [pscustomobject]@{
                            DateSnap = $datesnap
                            Organization  = $settings.Organization
                            NetworkName   = $network.name
                            AddRemoveSkip     = "Skip"
                            SSIDName            = $ssid.name
                            SSIDPassword        = $ssid.psk
                            Number              = $ssid.number
                            defaultVlanId       = $ssid.defaultVlanId
                            useVlanTagging      = $ssid.useVlanTagging
                            authMode            = $ssid.authMode
                            encryptionMode      = $ssid.encryptionMode
                            wpaencryptionMode   = $ssid.wpaencryptionMode
                            ipAssignmentMode    = $ssid.ipAssignmentMode
                            lanIsolationEnabled = $ssid.lanIsolationEnabled
                            visible             = $ssid.visible
                            Enabled             = $ssid.Enabled
                        } # object
                    } # ssids
                } # networks
                #
                $ExportCSVPath = "$($scriptDir)\Wifi\WifiSsids_$($date).csv"
                FolderCreate (Split-Path $ExportCSVPath -Parent)
                $objSSids | Sort-Object Organization,NetworkName,Name | Export-Csv -Path $ExportCSVPath -Encoding utf8 -NoTypeInformation
                Write-Host "Exported to: $(split-path $ExportCSVPath -leaf)"
                Write-Host ""
                Write-Host "To use the CSV for Update purposes, change the AddRemoveSkip column to Add or Remove or Skip"
                Write-Host "- Remove: Only the SSIDName matters, other columns are ignored.  Meraki slot name is returned to default (Unconfigured SSID)"
                Write-Host "- Add   : Existing SSIDName will be updated if found, otherwise added to next available slot (number is ignored)."
                Write-Host "- Skip  : Ignore this row. Rows can also be deleted."
                Write-Host ""
                If (askForChoice "Open CSV for editing now?") {
                    Start-Process $ExportCSVPath
                }
            } # report
            if ($choice -in "U")
            { # update
                if ($null -eq $csv_update_file) {
                    Write-Host "No CSV file found" -ForegroundColor Yellow
                    PressEnterToContinue
                    Continue
                }
                $file_name = PromptForString -Prompt "Type a file name or press enter (type 'exit' to cancel)" -defaultValue (Split-Path $csv_update_file -Leaf)
                if ($file_name -eq 'exit') {
                    Continue
                }
                $csv_update_file = "$($scriptDir)\Wifi\$($file_name)"
                Write-Host "  File : " -NoNewline
                write-host (Split-Path $csv_update_file -Leaf) -ForegroundColor Green
                $csvData = Import-Csv -Path $csv_update_file
                Write-Host "   Add : " -NoNewline
                Write-Host ($csvData | Where-Object AddRemoveSkip -eq "Add").count -ForegroundColor Green
                Write-Host "Remove : " -NoNewline
                Write-Host ($csvData | Where-Object AddRemoveSkip -eq "Remove").count -ForegroundColor Green
                Write-Host "  Skip : " -NoNewline
                Write-Host ($csvData | Where-Object AddRemoveSkip -eq "Skip").count -ForegroundColor Green
                Write-Host "------------------------"
                Write-Host " Total : " -NoNewline
                Write-Host $csvData.count -ForegroundColor Green
                $total_updates = ($csvData | Where-Object AddRemoveSkip -eq "Add").count + ($csvData | Where-Object AddRemoveSkip -eq "Remove").count 
                PressEnterToContinue "Press Enter to process $($total_updates) updates"
                # Network info
                $baseUrl = "https://api.meraki.com/api/v1"
                # Create the header for API calls
                $headers = @{
                    "X-Cisco-Meraki-API-Key" = $apiKey
                    "Content-Type"           = "application/json"
                }
                # Orgid
                $OrgId, $sReturn = Get-OrgID $apiKey $settings.Organization
                Write-Host $sReturn
                if ($sReturn.StartsWith("ERR")) {PressEnterToContinue;Continue}
                # Networks
                $Ssids_networkid = ""
                $networks, $sReturn = Get-Networks $apiKey $OrgId
                Write-Host $sReturn
                if ($sReturn.StartsWith("ERR")) {PressEnterToContinue;Continue}
                # Network info
                $actions = @("Remove","Add")
                ForEach ($action in $actions)
                { # action
                    $csvChanges = $csvData | Where-Object AddRemoveSkip -eq $action
                    $i = 0
                    ForEach ($csvChange in $csvChanges)
                    { # csvChange
                        $i += 1
                        Write-Host "$($action) $($i) [$($csvChange.NetworkName)] " -NoNewline
                        Write-host  $csvChange.SSIDName -ForegroundColor Yellow -NoNewline
                        $Network = $networks | Where-Object name -eq $csvChange.NetworkName | Select-Object -first 1
                        if ($null -eq $Network) { Write-Host "ERR: Couldn't find network $($csvChange.NetworkName)";PressEnterToContinue;exit}
                        $NetworkId = $Network.Id
                        $NetworkUrl = $Network.url
                        if ($Ssids_networkid -ne $NetworkId)
                        { # get ssids for this network
                            $Ssids, $sReturn = Get-Ssids $apikey $OrgId $NetworkId "yes"
                            $Ssids_networkid = $NetworkId
                        } # get ssids for this network
                        # Check if SSID exists (by name)
                        $ssid = $Ssids | Where-Object { $_.name -eq $csvChange.SSIDName } | Select-Object -First 1
                        # No SSID found matching name
                        if ($null -eq $ssid) {
                            if ($action -eq "Add")
                            { # Add
                                # Choose first unconfigured SSID slot (that is also disabled)
                                $ssid = $Ssids | Where-Object { ($_.name -like "Unconfigured SSID*") -and ($_.enabled -eq $false) } | Select-Object -First 1
                                if ($null -eq $ssid)  {
                                    Write-Host "ERR: No free slots for a new SSID" -ForegroundColor Yellow
                                    PressEnterToContinue
                                } # doesn't exist
                            } # Add
                            else
                            { # Remove
                                Write-Host " OK: Already removed" -ForegroundColor Green
                            } # Remove
                        }
                        if ($ssid)
                        { # ssid to update
                            Write-Host " Slot [$(1+$ssid.number)]" -NoNewline
                            if ($action -eq "add")
                            { # add
                                # targets for action: add
                                # basics
                                $target_name           = $csvChange.SSIDName
                                $target_enabled        = $csvChange.Enabled -ne 'false' # default is true unless explicit
                                $target_visible        = $csvChange.visible -ne 'false' # default is true unless explicit
                                # auth
                                $target_psk            = $csvChange.SSIDPassword
                                $target_authMode       = $csvChange.authMode
                                $target_encryptionMode = $csvChange.encryptionMode
                                # networking
                                $target_ipAssignmentMode    = if ($csvChange.ipAssignmentMode -eq '') {"Bridge mode"} else {$csvChange.ipAssignmentMode}
                                $target_lanIsolationEnabled = $csvChange.lanIsolationEnabled -eq 'true' # default is false unless explicit
                                $target_useVlanTagging = $csvChange.useVlanTagging -eq 'true' # default is false unless explicit
                                $target_defaultVlanId  = [int]$csvChange.defaultVlanId  # blank / null is 0
                            } # add
                            else
                            { # remove
                                # targets for action: remove
                                # basics
                                $target_name           = "Unconfigured SSID $(1+$ssid.number)"
                                $target_enabled        = $false
                                $target_visible        = $true
                                # auth
                                $target_psk            = $null
                                $target_authMode       = "open"
                                $target_encryptionMode = "open"
                                # networking
                                $target_ipAssignmentMode    = "NAT mode"
                                $target_lanIsolationEnabled = $false
                                $target_useVlanTagging = $false
                                $target_defaultVlanId  = 0
                            } # remove
                            # ipAssignmentMode
                            # Bridge mode: Normal network access
                            # Layer 3 roaming: Same as Bridge mode with a virtualization layer. Generally not advised since L2 roaming works, and L3 roaming creates an extra tunnel back to the orginal VLan (https://www.reddit.com/r/networking/comments/13dkpbt/meraki_l3_roaming_is_it_necessary/)
                            # NAT mode: (useVlanTagging,defaultVlanId must be null) clients are isolated from other wifi clients on a Meraki assigned network
                            if ($target_ipAssignmentMode -eq "NAT mode")
                            { # NAT mode
                                $target_useVlanTagging = $false # default is false unless explicit
                                $target_defaultVlanId  = 0 # 0 is same as null
                            } # NAT mode
                            if ($target_ipAssignmentMode -ne "Bridge mode") {
                                $target_lanIsolationEnabled = $false # lanIsolationEnabled is not supported in NAT mode or Layer 3 roaming mode
                            } # not Bridge mode
                            # Other adjustments
                            # see which update is needed
                            $sWarnings = @()
                            $payload= @{}
                            ## basics: name enabled visible lanIsolationEnabled
                            if ($ssid.name -ne $target_name)                               {$sWarnings += "   name:                Change [$($ssid.name)] to [$($target_name)]"                              ; $payload['name'] = $target_name}
                            if ($ssid.enabled -ne $target_enabled)                         {$sWarnings += "   enabled:             Change [$($ssid.enabled)] to [$($target_enabled)]"                        ; $payload['enabled'] = $target_enabled}
                            if ($ssid.visible -ne $target_visible)                         {$sWarnings += "   visible:             Change [$($ssid.visible)] to [$($target_visible)]"                        ; $payload['visible'] = $target_visible}
                            ## auth: psk authMode encryptionMode wpaencryptionMode
                            if (($ssid.psk -ne $target_psk) -and ($target_encryptionMode -ne "open")) {$sWarnings += "   psk:                 Change [$($ssid.psk)] to [$($target_psk)]"                                ; $payload['psk'] = $target_psk}
                            if ($ssid.authMode -ne $target_authMode)                       {$sWarnings += "   authMode:            Change [$($ssid.authMode)] to [$($target_authMode)]"                      ; $payload['authMode'] = $target_authMode}
                            if ($ssid.encryptionMode -ne $target_encryptionMode)           {$sWarnings += "   encryptionMode:      Change [$($ssid.encryptionMode)] to [$($target_encryptionMode)]"          ; $payload['encryptionMode'] = $target_encryptionMode}
                            ## networking: ipAssignmentMode useVlanTagging defaultVlanId
                            if ($ssid.ipAssignmentMode -ne $target_ipAssignmentMode)       {$sWarnings += "   ipAssignmentMode:    Change [$($ssid.ipAssignmentMode)] to [$($target_ipAssignmentMode)]"      ; $payload['ipAssignmentMode'] = $target_ipAssignmentMode}
                            $ssid_defaultVlanId = [int]$ssid.defaultVlanId # null/blank is 0
                            if ($ssid_defaultVlanId -ne $target_defaultVlanId)             {$sWarnings += "   defaultVlanId:       Change [$($ssid.defaultVlanId)] to [$($target_defaultVlanId)]"            ; $payload['defaultVlanId'] = $target_defaultVlanId}
                            $ssid_useVlanTagging = if($null -eq $ssid.useVlanTagging) {$false} else {$ssid.useVlanTagging -eq 'true'} # default is false unless explicitly null
                            if ($ssid_useVlanTagging -ne $target_useVlanTagging)           {$sWarnings += "   useVlanTagging:      Change [$($ssid.useVlanTagging)] to [$($target_useVlanTagging)]"          ; $payload['useVlanTagging'] = $target_useVlanTagging}
                            $ssid_lanIsolationEnabled = if($null -eq $ssid.lanIsolationEnabled) {$false} else {$ssid.lanIsolationEnabled -eq 'true'} # default is false unless explicitly null
                            if ($ssid_lanIsolationEnabled -ne $target_lanIsolationEnabled) {$sWarnings += "   lanIsolationEnabled: Change [$($ssid.lanIsolationEnabled)] to [$($target_lanIsolationEnabled)]"; $payload['lanIsolationEnabled'] = $target_lanIsolationEnabled}
                            ##
                            if ($sWarnings.count -eq 0)
                            { # no update needed
                                Write-Host " OK: Already set properly" -ForegroundColor Green
                            } # no update needed
                            else
                            { # update needed
                                Write-Host ""
                                $sWarnings | Out-Host
                                $uri = "$baseUrl/networks/$NetworkId/wireless/ssids/$($ssid.number)"
                                if ($UpdateChoice -ne "Update All") {
                                    $UpdateChoice = askForChoice $msg -Choices @("&Update","Update &All","&Skip","E&xit") -DefaultChoice 1 -ReturnString
                                    if ($UpdateChoice -eq "Exit") {
                                        Exit
                                    }
                                } # update choice
                                if ($UpdateChoice -eq "Skip") {
                                    Write-Host "    Skipping"  -ForegroundColor Yellow
                                } # skip
                                else { # not skip
                                    try {
                                        $results = Invoke-RestMethod -Uri $uri -Headers $headers -Method Put -Body ($payload | ConvertTo-Json -Depth 5)
                                    } catch {
                                        $warning = $_
                                        Write-Host "ERR: $($warning.ToString())" -ForegroundColor Yellow
                                        PressEnterToContinue
                                    }
                                    Write-Host "    OK: Updated in network [$($NetworkUrl)] $($results.wpaEncryptionMode)"  -ForegroundColor Yellow
                                    $ssids_networkid = "RESET" # force ssids to be reloaded
                                } # not skip
                            } # update needed
                        } # ssid to update
                    } # csvChange
                } # action
            } # update
            # Done with menu choice
            Write-Host "Done"
            Start-sleep 2
        } While ($true) # loop until Break 
    } # Wifi management submenu
    if ($choice -eq "R")
    { # Reports submenu
        Do { # action
            Write-Host "--------------- Reports ---------------"
            Write-Host "[C] Clients report (CSV across all networks)"
            Write-Host "[X] Exit to main menu"
            Write-Host "-------------------------------------------------------"
            $choice = PromptForString "Choice [blank to exit]"
            if (($choice -eq "") -or ($choice -eq "X")) {
                Break
            } # Exit
            if ($choice -eq "C")
            { # Clients report
                # Orgid
                $OrgId, $sReturn = Get-OrgID $apiKey $settings.Organization
                Write-Host $sReturn
                if ($sReturn.StartsWith("ERR")) {PressEnterToContinue;Continue}
                # Networks
                $networks, $sReturn = Get-Networks $apiKey $OrgId
                Write-Host $sReturn
                if ($sReturn.StartsWith("ERR")) {PressEnterToContinue;Continue}
                $date = Get-Date -Format "yyyy-MM-dd_HH-mm-ss"
                $datesnap = Get-Date -Format "yyyy-MM-dd"
                $objClients = @()
                $i_count = $networks.Count
                $i = 0
                ForEach ($network in $networks) {
                    $i += 1
                    Write-Host " Network $($i) of $($i_count): $($network.name)" -NoNewline
                    $clients, $sReturn = Get-Clients $apiKey $network.id
                    Write-Host "    $($sReturn)"
                    if ($sReturn.StartsWith("ERR")) { Continue }
                    ForEach ($client in $clients) {
                        # Compute usage string (KB -> readable)
                        $usageSentKB   = if ($client.usage.sent)  { [double]$client.usage.sent  } else { 0 }
                        $usageRecvKB   = if ($client.usage.recv)  { [double]$client.usage.recv  } else { 0 }
                        $usageTotalKB  = $usageSentKB + $usageRecvKB
                        if     ($usageTotalKB -ge 1073741824) { $usageStr = "{0:N2} TB" -f ($usageTotalKB / 1073741824) }
                        elseif ($usageTotalKB -ge 1048576)    { $usageStr = "{0:N2} GB" -f ($usageTotalKB / 1048576) }
                        elseif ($usageTotalKB -ge 1024)       { $usageStr = "{0:N2} MB" -f ($usageTotalKB / 1024) }
                        else                                  { $usageStr = "{0:N2} KB" -f $usageTotalKB }
                        $objClients += [pscustomobject]@{
                            DateSnap      = $datesnap
                            Organization  = $settings.Organization
                            NetworkName   = $network.name
                            Status        = $client.status
                            Description   = $client.description
                            RecentSSID    = $client.ssid
                            Usage         = $usageStr
                            UsageSentKB   = $usageSentKB
                            UsageRecvKB   = $usageRecvKB
                            DeviceType    = $client.deviceTypePrediction
                            OS            = $client.os
                            MACAddress    = $client.mac
                            IPv4Address   = $client.ip
                            IPv6Address   = $client.ip6
                            Port          = $client.switchport
                            NamedVLAN     = $client.namedVlan
                            VLAN          = $client.vlan
                            Manufacturer  = $client.manufacturer
                            FirstSeen     = $client.firstSeen
                            LastSeen      = $client.lastSeen
                            RecentDevice  = $client.recentDeviceName
                        } # object
                    } # client
                } # network
                $ExportCSVPath = "$($scriptDir)\Reports\Clients_$($date).csv"
                FolderCreate (Split-Path $ExportCSVPath -Parent)
                $objClients | Sort-Object Organization,NetworkName,Description | Export-Csv -Path $ExportCSVPath -Encoding utf8 -NoTypeInformation
                Write-Host "Exported $($objClients.Count) clients to: $(Split-Path $ExportCSVPath -Leaf)" -ForegroundColor Green
                If (askForChoice "Open CSV now?") {
                    Start-Process $ExportCSVPath
                }
            } # Clients report
            # Done with menu choice
            Write-Host "Done"
            Start-sleep 2
        } While ($true) # loop until Break
    } # Reports submenu
    if ($choice -eq "A")
    { # apikey update
        $retVal = APIkeyUpdate $settings $csvFile
        if ($retVal -eq "OK") {
            Write-Host "Settings updated" -ForegroundColor Green
            $apiKey = Decryptstring $settings.$api_key_valuename
        }
        else {
            Write-Host "Settings not updated" -ForegroundColor Yellow
        }
    } # apikey update
    # Done with menu choice
    Write-Host "Done"
    Start-sleep 2
} While ($true) # loop until Break 
#region Transcript Save
Stop-Transcript | Out-Null
$TranscriptTarget = "$($scriptDir)\Logs\$($scriptBase)_$(Get-Date -format "yyyy-MM-dd HH-mm-ss")_transcript.txt"
New-Item -Path (Split-path $TranscriptTarget -Parent) -ItemType Directory -Force | Out-Null
If (Test-Path $TranscriptTarget) {Remove-Item $TranscriptTarget -Force}
Move-Item $Transcript $TranscriptTarget -Force
Write-Host "Exited. Transcript saved to: $(Split-path $TranscriptTarget -Leaf)"
#endregion Transcript Save