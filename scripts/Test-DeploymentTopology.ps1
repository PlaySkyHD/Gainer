[CmdletBinding()]
param(
    [string]$ComposeFile = "deploy/compose.yaml"
)

$ErrorActionPreference = "Stop"
$repositoryRoot = Split-Path -Parent $PSScriptRoot
$composePath = Join-Path $repositoryRoot $ComposeFile
$temporaryEnvironment = @{
    GAINER_EDGE_PORT = "8081"
    GAINER_SITE_ADDRESS = ":80"
    GAINER_SECRETS_DIR = (Join-Path $repositoryRoot "deploy")
    RESTIC_REPOSITORY = "s3:https://s3.example.invalid/topology-validation/gainer"
    OPENFOODFACTS_CONTACT_EMAIL = "topology@example.invalid"
}
$previousEnvironment = @{}

try {
    foreach ($entry in $temporaryEnvironment.GetEnumerator()) {
        $previousEnvironment[$entry.Key] = [Environment]::GetEnvironmentVariable($entry.Key, "Process")
        [Environment]::SetEnvironmentVariable($entry.Key, $entry.Value, "Process")
    }

    $rendered = & docker compose -f $composePath --profile operations config --format json
    if ($LASTEXITCODE -ne 0) {
        throw "docker compose config failed with exit code $LASTEXITCODE."
    }

    $configuration = $rendered | ConvertFrom-Json
    $edgePorts = @($configuration.services.edge.ports)
    if ($edgePorts.Count -ne 1) {
        throw "Edge must publish exactly one port, but publishes $($edgePorts.Count)."
    }

    $edgePort = $edgePorts[0]
    if ($edgePort.host_ip -ne "127.0.0.1" -or
        [string]$edgePort.published -ne "8081" -or
        [string]$edgePort.target -ne "80") {
        throw "Edge must bind 127.0.0.1:8081 to container port 80."
    }

    foreach ($serviceName in @("api", "migrator", "postgres")) {
        $publishedPorts = $configuration.services.$serviceName.PSObject.Properties["ports"]
        if ($null -ne $publishedPorts -and @($publishedPorts.Value).Count -ne 0) {
            throw "Service '$serviceName' must not publish a host port."
        }
    }

    if ($configuration.services.edge.environment.GAINER_SITE_ADDRESS -ne ":80") {
        throw "The internal edge must serve plain HTTP on port 80."
    }

    if ($configuration.services.api.environment.OpenFoodFacts__ContactEmail -ne "topology@example.invalid") {
        throw "The API must receive the required Open Food Facts contact identity."
    }

    $postgresDataVolume = @(
        @($configuration.services.postgres.volumes) |
            Where-Object { $_.target -eq "/var/lib/postgresql" }
    )
    if ($postgresDataVolume.Count -ne 1) {
        throw "PostgreSQL 18 data must be mounted at /var/lib/postgresql."
    }

    $backup = $configuration.services.backup
    $backupSecrets = @(@($backup.secrets) | ForEach-Object { $_.source })
    foreach ($secretName in @("restic_password", "s3_access_key_id", "s3_secret_access_key")) {
        if ($backupSecrets -notcontains $secretName) {
            throw "The backup service must receive the '$secretName' secret."
        }
    }

    if ($backup.environment.S3_ACCESS_KEY_ID_FILE -ne "/run/secrets/s3_access_key_id" -or
        $backup.environment.S3_SECRET_ACCESS_KEY_FILE -ne "/run/secrets/s3_secret_access_key") {
        throw "The backup service must read its S3 keys from the Docker secret files."
    }

    if (-not ([string]$backup.environment.RESTIC_REPOSITORY).StartsWith("s3:")) {
        throw "The backup repository must use the s3: backend."
    }

    foreach ($service in $configuration.services.PSObject.Properties) {
        $logging = $service.Value.PSObject.Properties["logging"]
        $options = if ($null -ne $logging) { $logging.Value.PSObject.Properties["options"] } else { $null }
        if ($null -eq $logging -or
            $logging.Value.driver -ne "json-file" -or
            $null -eq $options -or
            [string]$options.Value."max-size" -ne "10m" -or
            [string]$options.Value."max-file" -ne "5") {
            throw "Service '$($service.Name)' must rotate its json-file log with max-size 10m and max-file 5."
        }
    }

    Write-Host "Deployment topology passed: only 127.0.0.1:8081 is published and every service log is capped."
}
finally {
    foreach ($entry in $previousEnvironment.GetEnumerator()) {
        [Environment]::SetEnvironmentVariable($entry.Key, $entry.Value, "Process")
    }
}
