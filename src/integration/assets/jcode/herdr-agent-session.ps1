# installed by herdr
# managed by herdr; reinstalling or updating the integration overwrites this file.
# add custom hooks beside this file instead of editing it.
# HERDR_INTEGRATION_ID=jcode
# HERDR_INTEGRATION_VERSION=1

param([string]$Action = "")

if ($Action -ne "session") { exit 0 }
if ($env:HERDR_ENV -ne "1") { exit 0 }
if ([string]::IsNullOrWhiteSpace($env:HERDR_PANE_ID)) { exit 0 }
if ([string]::IsNullOrWhiteSpace($env:HERDR_SOCKET_PATH)) { exit 0 }

$payload = $null
if (-not [string]::IsNullOrWhiteSpace($env:JCODE_HOOK_PAYLOAD)) {
    try {
        $payload = $env:JCODE_HOOK_PAYLOAD | ConvertFrom-Json
    } catch {
        $payload = $null
    }
}

$hookEvent = $env:JCODE_HOOK_EVENT
if ([string]::IsNullOrWhiteSpace($hookEvent) -and $null -ne $payload -and $payload.event -is [string]) {
    $hookEvent = $payload.event
}
if (-not [string]::IsNullOrWhiteSpace($hookEvent) -and $hookEvent -ne "session_start") { exit 0 }

$sessionId = $env:JCODE_HOOK_SESSION_ID
if ([string]::IsNullOrWhiteSpace($sessionId) -and $null -ne $payload -and $payload.session_id -is [string]) {
    $sessionId = $payload.session_id
}
if ([string]::IsNullOrWhiteSpace($sessionId)) { exit 0 }

$rawSource = $env:JCODE_HOOK_SOURCE
if ([string]::IsNullOrWhiteSpace($rawSource) -and $null -ne $payload -and $payload.source -is [string]) {
    $rawSource = $payload.source
}
$sessionStartSource = switch ($rawSource) {
    "create" { "startup" }
    "attach" { "startup" }
    "startup" { "startup" }
    "resume" { "resume" }
    default { $null }
}

$seq = [DateTime]::UtcNow.Ticks
$herdr = if ([string]::IsNullOrWhiteSpace($env:HERDR_BIN_PATH)) { "herdr" } else { $env:HERDR_BIN_PATH }
$herdrArgs = @(
    "pane", "report-agent-session", $env:HERDR_PANE_ID,
    "--source", "herdr:jcode",
    "--agent", "jcode",
    "--seq", "$seq",
    "--agent-session-id", "$sessionId"
)
if (-not [string]::IsNullOrWhiteSpace($sessionStartSource)) {
    $herdrArgs += @("--session-start-source", "$sessionStartSource")
}
try {
    & $herdr @herdrArgs 2>$null | Out-Null
} catch {
}
