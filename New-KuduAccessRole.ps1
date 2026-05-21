<#
.SYNOPSIS
    Creates a custom Azure role for Kudu access and assigns it to users.

.DESCRIPTION
    This script creates a custom Azure role named "App Service Kudu Access" that grants
    the minimum permissions required to access Kudu (Advanced Tools) for Azure App Services.
    It can also assign the role to specified users or service principals.

.PARAMETER SubscriptionId
    The Azure subscription ID where the role should be created.

.PARAMETER AssignToUser
    Email address (UPN) of the user to assign the role to (optional).
    For native Azure AD users only. For guest users, use AssignToObjectId instead.

.PARAMETER AssignToObjectId
    Object ID of the user or service principal to assign the role to (optional).
    Recommended for guest/external users.

.PARAMETER AssignToServicePrincipal
    Object ID of the service principal to assign the role to (optional).
    Deprecated: Use AssignToObjectId instead.

.PARAMETER ResourceGroupName
    Resource group name to scope the role assignment (optional, defaults to subscription scope).

.PARAMETER AppServiceName
    App Service name to scope the role assignment (optional, requires ResourceGroupName).

.PARAMETER IncludeExtendedPermissions
    Include additional permissions for extended Kudu functionality (config read, slots, etc.).
    By default, only the minimum permission (Microsoft.Web/sites/publish/Action) is granted.

.EXAMPLE
    .\New-KuduAccessRole.ps1 -SubscriptionId "12345678-1234-1234-1234-123456789abc"

.EXAMPLE
    .\New-KuduAccessRole.ps1 -SubscriptionId "12345678-1234-1234-1234-123456789abc" -AssignToUser "user@contoso.com"

.EXAMPLE
    .\New-KuduAccessRole.ps1 -SubscriptionId "12345678-1234-1234-1234-123456789abc" -AssignToUser "user@contoso.com" -ResourceGroupName "MyRG" -AppServiceName "MyAppService"

.EXAMPLE
    .\New-KuduAccessRole.ps1 -SubscriptionId "12345678-1234-1234-1234-123456789abc" -IncludeExtendedPermissions
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$SubscriptionId,

    [Parameter(Mandatory = $false)]
    [string]$AssignToUser,

    [Parameter(Mandatory = $false)]
    [string]$AssignToObjectId,

    [Parameter(Mandatory = $false)]
    [string]$AssignToServicePrincipal,

    [Parameter(Mandatory = $false)]
    [string]$ResourceGroupName,

    [Parameter(Mandatory = $false)]
    [string]$AppServiceName,

    [Parameter(Mandatory = $false)]
    [switch]$IncludeExtendedPermissions
)

# Check if Az module is installed
if (-not (Get-Module -ListAvailable -Name Az.Accounts)) {
    Write-Error "Azure PowerShell module (Az) is not installed. Install it with: Install-Module -Name Az -Scope CurrentUser"
    exit 1
}

# Import required modules
Import-Module Az.Accounts
Import-Module Az.Resources

# Connect to Azure (will prompt for authentication if not already connected)
try {
    $context = Get-AzContext
    if (-not $context) {
        Write-Host "Connecting to Azure..." -ForegroundColor Cyan
        Connect-AzAccount
    }
    else {
        Write-Host "Already connected to Azure as $($context.Account.Id)" -ForegroundColor Green
    }
}
catch {
    Write-Error "Failed to connect to Azure: $_"
    exit 1
}

# Set the subscription context
try {
    Write-Host "Setting subscription context to: $SubscriptionId" -ForegroundColor Cyan
    Set-AzContext -SubscriptionId $SubscriptionId | Out-Null
}
catch {
    Write-Error "Failed to set subscription context: $_"
    exit 1
}

# Define the custom role
if ($IncludeExtendedPermissions) {
    $roleName = "App Service Kudu Access (Extended)"
    $roleDescription = "Grants access to Kudu (Advanced Tools) with extended permissions for Azure App Services"
}
else {
    $roleName = "App Service Kudu Access"
    $roleDescription = "Grants minimum permissions to access Kudu (Advanced Tools) for Azure App Services"
}

# Check if role already exists
$existingRole = Get-AzRoleDefinition -Name $roleName -ErrorAction SilentlyContinue

if ($existingRole) {
    Write-Host "Role '$roleName' already exists. Skipping role creation." -ForegroundColor Yellow
    $role = $existingRole
}
else {
    Write-Host "Creating custom role: $roleName" -ForegroundColor Cyan

    # Define role permissions
    $role = [Microsoft.Azure.Commands.Resources.Models.Authorization.PSRoleDefinition]::new()
    $role.Name = $roleName
    $role.Description = $roleDescription
    $role.IsCustom = $true

    # Minimum permission required for Kudu access (per Microsoft documentation)
    # https://learn.microsoft.com/en-us/azure/app-service/resources-kudu
    $role.Actions = @(
        "Microsoft.Web/sites/publish/Action"                 # Access Kudu (minimum required)
    )

    # Add extended permissions if requested
    if ($IncludeExtendedPermissions) {
        $role.Actions += @(
            "Microsoft.Web/sites/read",                          # View App Service properties
            "Microsoft.Web/sites/config/list/action",            # List App Service configuration
            "Microsoft.Web/sites/config/read",                   # Read App Service configuration
            "Microsoft.Web/sites/slots/read",                    # View deployment slots
            "Microsoft.Web/sites/slots/config/list/action",      # List slot configuration
            "Microsoft.Web/sites/slots/config/read",             # Read slot configuration
            "Microsoft.Web/sites/slots/publish/Action",          # Access Kudu for slots
            "Microsoft.Resources/subscriptions/resourceGroups/read" # Read resource groups
        )
    }

    $role.NotActions = @()
    $role.DataActions = @()
    $role.NotDataActions = @()

    # Set assignable scopes
    $role.AssignableScopes = @("/subscriptions/$SubscriptionId")

    # Create the role
    try {
        New-AzRoleDefinition -Role $role | Out-Null
        Write-Host "Successfully created role: $roleName" -ForegroundColor Green
        
        # Wait a moment for the role to propagate
        Start-Sleep -Seconds 10
        
        # Retrieve the newly created role
        $role = Get-AzRoleDefinition -Name $roleName
    }
    catch {
        Write-Error "Failed to create role: $_"
        exit 1
    }
}

# Display role information
Write-Host "`nRole Details:" -ForegroundColor Cyan
Write-Host "  Name: $($role.Name)"
Write-Host "  Id: $($role.Id)"
Write-Host "  Description: $($role.Description)"
Write-Host "  Permissions:"
foreach ($action in $role.Actions) {
    Write-Host "    - $action" -ForegroundColor Gray
}

# Assign role if requested
if ($AssignToUser -or $AssignToObjectId -or $AssignToServicePrincipal) {
    Write-Host "`nAssigning role..." -ForegroundColor Cyan

    # Determine the scope
    $scope = "/subscriptions/$SubscriptionId"
    
    if ($AppServiceName) {
        if (-not $ResourceGroupName) {
            Write-Error "ResourceGroupName is required when AppServiceName is specified."
            exit 1
        }
        $scope = "/subscriptions/$SubscriptionId/resourceGroups/$ResourceGroupName/providers/Microsoft.Web/sites/$AppServiceName"
        Write-Host "  Scope: App Service - $AppServiceName" -ForegroundColor Gray
    }
    elseif ($ResourceGroupName) {
        $scope = "/subscriptions/$SubscriptionId/resourceGroups/$ResourceGroupName"
        Write-Host "  Scope: Resource Group - $ResourceGroupName" -ForegroundColor Gray
    }
    else {
        Write-Host "  Scope: Subscription - $SubscriptionId" -ForegroundColor Gray
    }

    # Assign to user by email (native Azure AD users)
    if ($AssignToUser) {
        try {
            Write-Host "  Assigning to user: $AssignToUser" -ForegroundColor Gray
            New-AzRoleAssignment -SignInName $AssignToUser -RoleDefinitionName $roleName -Scope $scope -ErrorAction Stop | Out-Null
            Write-Host "Successfully assigned role to user: $AssignToUser" -ForegroundColor Green
        }
        catch {
            if ($_.Exception.Message -like "*already exists*") {
                Write-Host "Role assignment already exists for user: $AssignToUser" -ForegroundColor Yellow
            }
            elseif ($_.Exception.Message -like "*PrincipalId*" -or $_.Exception.Message -like "*not found*") {
                Write-Warning "Failed to find user by email. For guest users, use -AssignToObjectId instead."
                Write-Host "\nTo get the ObjectId for a guest user, run:" -ForegroundColor Cyan
                Write-Host "  Get-AzADUser -Mail '$AssignToUser' | Select-Object Id, DisplayName, Mail" -ForegroundColor Gray
                Write-Error "Failed to assign role: $_"
            }
            else {
                Write-Error "Failed to assign role to user: $_"
            }
        }
    }

    # Assign to user or service principal by ObjectId (recommended for guest users)
    if ($AssignToObjectId) {
        try {
            Write-Host "  Assigning to ObjectId: $AssignToObjectId" -ForegroundColor Gray
            New-AzRoleAssignment -ObjectId $AssignToObjectId -RoleDefinitionName $roleName -Scope $scope -ErrorAction Stop | Out-Null
            Write-Host "Successfully assigned role to ObjectId: $AssignToObjectId" -ForegroundColor Green
        }
        catch {
            if ($_.Exception.Message -like "*already exists*") {
                Write-Host "Role assignment already exists for ObjectId: $AssignToObjectId" -ForegroundColor Yellow
            }
            else {
                Write-Error "Failed to assign role to ObjectId: $_"
            }
        }
    }

    # Assign to service principal (deprecated - use AssignToObjectId)
    if ($AssignToServicePrincipal) {
        Write-Warning "The -AssignToServicePrincipal parameter is deprecated. Use -AssignToObjectId instead."
        try {
            Write-Host "  Assigning to service principal: $AssignToServicePrincipal" -ForegroundColor Gray
            New-AzRoleAssignment -ObjectId $AssignToServicePrincipal -RoleDefinitionName $roleName -Scope $scope -ErrorAction Stop | Out-Null
            Write-Host "Successfully assigned role to service principal: $AssignToServicePrincipal" -ForegroundColor Green
        }
        catch {
            if ($_.Exception.Message -like "*already exists*") {
                Write-Host "Role assignment already exists for service principal: $AssignToServicePrincipal" -ForegroundColor Yellow
            }
            else {
                Write-Error "Failed to assign role to service principal: $_"
            }
        }
    }
}

Write-Host "`nScript completed successfully!" -ForegroundColor Green
Write-Host "`nTo assign this role to additional users, use:" -ForegroundColor Cyan
Write-Host "  New-AzRoleAssignment -SignInName 'user@domain.com' -RoleDefinitionName '$roleName' -Scope '/subscriptions/$SubscriptionId'" -ForegroundColor Gray
