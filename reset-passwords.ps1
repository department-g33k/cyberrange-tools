Import-Module ActiveDirectory

# Prompt for domain admin credentials
$AdminCredential = Get-Credential -Message "Enter domain administrator credentials"

# Ask for usernames
$UserInput = Read-Host "Enter comma-separated usernames, for example: jsmith,adoe,bwayne"

$Usernames = $UserInput -split "," | ForEach-Object {
    $_.Trim()
} | Where-Object {
    $_ -ne ""
}

# Password generator
function New-RandomPassword {
    param (
        [int]$Length = 16
    )

    $Uppercase = "ABCDEFGHJKLMNPQRSTUVWXYZ"
    $Lowercase = "abcdefghijkmnopqrstuvwxyz"
    $Numbers   = "23456789"
    $Symbols   = "!@#$%^&*-_=+?"

    $AllChars = $Uppercase + $Lowercase + $Numbers + $Symbols

    $PasswordChars = @()

    # Ensure complexity requirements are met
    $PasswordChars += $Uppercase[(Get-Random -Minimum 0 -Maximum $Uppercase.Length)]
    $PasswordChars += $Lowercase[(Get-Random -Minimum 0 -Maximum $Lowercase.Length)]
    $PasswordChars += $Numbers[(Get-Random -Minimum 0 -Maximum $Numbers.Length)]
    $PasswordChars += $Symbols[(Get-Random -Minimum 0 -Maximum $Symbols.Length)]

    for ($i = $PasswordChars.Count; $i -lt $Length; $i++) {
        $PasswordChars += $AllChars[(Get-Random -Minimum 0 -Maximum $AllChars.Length)]
    }

    # Shuffle characters
    return -join ($PasswordChars | Sort-Object { Get-Random })
}

$Results = @()

foreach ($Username in $Usernames) {
    try {
        $User = Get-ADUser -Identity $Username -Credential $AdminCredential -ErrorAction Stop

        $NewPasswordPlain = New-RandomPassword -Length 18
        $NewPasswordSecure = ConvertTo-SecureString $NewPasswordPlain -AsPlainText -Force

        Set-ADAccountPassword `
            -Identity $User.DistinguishedName `
            -Reset `
            -NewPassword $NewPasswordSecure `
            -Credential $AdminCredential `
            -ErrorAction Stop

        # Optional: force user to change password at next login
        Set-ADUser `
            -Identity $User.DistinguishedName `
            -ChangePasswordAtLogon $true `
            -Credential $AdminCredential `
            -ErrorAction Stop

        # Optional: unlock account after reset
        Unlock-ADAccount `
            -Identity $User.DistinguishedName `
            -Credential $AdminCredential `
            -ErrorAction SilentlyContinue

        $Results += [PSCustomObject]@{
            Username = $Username
            Status   = "Password reset successfully"
            Password = $NewPasswordPlain
        }
    }
    catch {
        $Results += [PSCustomObject]@{
            Username = $Username
            Status   = "Failed: $($_.Exception.Message)"
            Password = ""
        }
    }
}

# Display results
$Results | Format-Table -AutoSize

# Export results to CSV
$Timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$OutputPath = ".\PasswordResetResults-$Timestamp.csv"

$Results | Export-Csv -Path $OutputPath -NoTypeInformation

Write-Host ""
Write-Host "Results exported to: $OutputPath"
Write-Host "Handle the CSV securely because it contains plaintext passwords." -ForegroundColor Yellow
