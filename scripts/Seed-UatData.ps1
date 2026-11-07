# Seeds mock UAT data through the local Functions API, so account balances are computed by
# TransactionService rather than written directly. Safe to re-run: records that already exist (by
# fixed id) are skipped. Point the API at a throwaway database (DatabaseName in local.settings.json).
#   pwsh scripts/Seed-UatData.ps1 [-Api http://localhost:7071/api]
param([string]$Api = "http://localhost:7071/api")
$ErrorActionPreference = "Stop"

function Exists($path) {
    try { $null = Invoke-RestMethod "$Api/$path"; $true } catch { $false }
}
function Post($path, $body, $label) {
    Invoke-RestMethod "$Api/$path" -Method Post -ContentType "application/json" -Body ($body | ConvertTo-Json) | Out-Null
    Write-Host "  created $label"
}

$checking = "a0000000-0000-4000-8000-000000000001"
$savings  = "a0000000-0000-4000-8000-000000000002"
$scouts = [ordered]@{
    "a0000000-0000-4000-8000-000000000101" = @("2001", "Avery Johnson")
    "a0000000-0000-4000-8000-000000000102" = @("2002", "Jordan Lee")
    "a0000000-0000-4000-8000-000000000103" = @("2003", "Sam Patel")
    "a0000000-0000-4000-8000-000000000104" = @("2004", "Riley Chen")
    "a0000000-0000-4000-8000-000000000105" = @("2005", "Morgan Diaz")
}
$avery, $jordan, $sam, $riley, $morgan = @($scouts.Keys)

Write-Host "Accounts"
foreach ($g in @(@($checking, "1000", "Troop Checking"), @($savings, "1001", "Troop Savings"))) {
    if (Exists "account/$($g[0])") { continue }
    Post "CreateAccount" @{ id = $g[0]; recordId = $g[1]; accountName = $g[2]; softAccount = $false; balance = 0 } $g[2]
}
foreach ($id in $scouts.Keys) {
    if (Exists "account/$id") { continue }
    $s = $scouts[$id]
    Post "CreateAccount" @{ id = $id; recordId = $s[0]; accountName = $s[1]; softAccount = $true; generalAccountId = $checking; balance = 0 } $s[1]
}

$campout = "e0000000-0000-4000-8000-000000000101"
$popcorn = "e0000000-0000-4000-8000-000000000102"
$lockin  = "e0000000-0000-4000-8000-000000000103"
$summer  = "e0000000-0000-4000-8000-000000000104"
Write-Host "Events"
foreach ($e in @(
    @($campout, "E101", "Fall Campout 2026"),
    @($popcorn, "E102", "Popcorn Fundraiser 2026"),
    @($lockin,  "E103", "Winter Lock-In"),
    @($summer,  "E104", "Summer Camp 2027 Deposits"))) {
    if (Exists "events/$($e[0])") { continue }
    Post "events" @{ id = $e[0]; recordId = $e[1]; eventName = $e[2]; balance = 0 } $e[2]
}

# Soft-account entries post to the scout (to) and Troop Checking (general); general-only entries are
# troop expenses; transfers move money from -> to and skip the general account.
Write-Host "Transactions"
$n = 0
foreach ($t in @(
    @{ dateIncurred = "2026-09-08"; transactionMethod = "Cash";           direction = "Credit"; amount = 45.00;  toAccountId = $avery;  generalAccountId = $checking; eventId = $campout; description = "Campout fee" },
    @{ dateIncurred = "2026-09-09"; transactionMethod = "Check";          direction = "Credit"; amount = 45.00;  toAccountId = $jordan; generalAccountId = $checking; eventId = $campout; description = "Campout fee"; checkNumber = "1043" },
    @{ dateIncurred = "2026-09-10"; transactionMethod = "DigitalPayment"; direction = "Credit"; amount = 45.00;  toAccountId = $sam;    generalAccountId = $checking; eventId = $campout; description = "Campout fee"; digitalPaymentInfo = "Venmo - Patel family" },
    @{ dateIncurred = "2026-09-18"; transactionMethod = "Check";          direction = "Debit";  amount = 182.40;                          generalAccountId = $checking; eventId = $campout; description = "Campout groceries"; checkNumber = "5012" },
    @{ dateIncurred = "2026-09-21"; transactionMethod = "Cash";           direction = "Credit"; amount = 120.00; toAccountId = $riley;  generalAccountId = $checking; eventId = $popcorn; description = "Popcorn sales" },
    @{ dateIncurred = "2026-09-22"; transactionMethod = "Cash";           direction = "Credit"; amount = 86.50;  toAccountId = $morgan; generalAccountId = $checking; eventId = $popcorn; description = "Popcorn sales" },
    @{ dateIncurred = "2026-09-25"; transactionMethod = "Check";          direction = "Debit";  amount = 300.00;                          generalAccountId = $checking; eventId = $popcorn; description = "Popcorn order invoice"; checkNumber = "5013" },
    @{ dateIncurred = "2026-09-28"; transactionMethod = "Transfer";       direction = "Credit"; amount = 30.00;  fromAccountId = $avery; toAccountId = $jordan;                          description = "Covering half of Jordan's fee" },
    @{ dateIncurred = "2026-09-30"; transactionMethod = "Transfer";       direction = "Credit"; amount = 500.00; fromAccountId = $checking; toAccountId = $savings;                      description = "Move reserve to savings" },
    @{ dateIncurred = "2026-10-01"; transactionMethod = "DigitalPayment"; direction = "Credit"; amount = 150.00; toAccountId = $sam;    generalAccountId = $checking; eventId = $summer;  description = "Summer camp deposit"; digitalPaymentInfo = "Zelle - Patel family" },
    @{ dateIncurred = "2026-10-02"; transactionMethod = "Cash";           direction = "Credit"; amount = 25.00;  toAccountId = $riley;  generalAccountId = $checking; eventId = $lockin;  description = "Lock-in fee" },
    @{ dateIncurred = "2026-10-03"; transactionMethod = "Cash";           direction = "Debit";  amount = 20.00;  toAccountId = $morgan; generalAccountId = $checking; eventId = $lockin;  description = "Refund - can't attend" },
    # Ids come from list position, so add new entries at the end; dates needn't follow id order.
    @{ dateIncurred = "2026-09-01"; transactionMethod = "Check";          direction = "Credit"; amount = 2500.00;                         generalAccountId = $checking;                     description = "Opening balance carried over"; checkNumber = "0000" })) {
    $n++
    $id = "70000000-0000-4000-8000-{0:D12}" -f $n
    if (Exists "transactions/$id") { continue }
    $t.id = $id
    $t.recordId = "{0}" -f (10000 + $n)
    Post "transactions" $t "$($t.dateIncurred) $($t.description) $($t.amount)"
}

Write-Host "`nBalances"
(Invoke-RestMethod "$Api/GetAllAccounts") | Sort-Object recordId | ForEach-Object { "  {0,-16} {1,10:N2}" -f $_.accountName, $_.balance }
