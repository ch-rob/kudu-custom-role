# End-to-End Testing Guide - Kudu Access Role

This guide provides a complete walkthrough for testing the custom Kudu access role, from inviting a new user to verifying their access to Kudu.

## Test Scenario Overview

This test validates that:
1. Users without the custom role cannot access Kudu
2. After assigning the custom role, users can successfully access Kudu
3. The role grants appropriate permissions without over-provisioning access

## Prerequisites

- Azure subscription with an existing App Service
- Permission to invite users and assign roles (Owner or User Access Administrator)
- A test user email address (can be an external user)

## Test Steps

### Step 1: Invite Test User to Azure AD

#### Via Azure Portal

1. Sign in to the [Azure Portal](https://portal.azure.com)
2. Navigate to **Microsoft Entra ID** (formerly Azure AD)
3. In the left menu, click **Users**
4. Click **+ New user** → **Invite external user**
5. Fill in the details:
   - **Email**: Enter the test user's email address (e.g., `testuser@external.com`)
   - **Display name**: `Test User - Kudu Access`
   - **Personal message**: Optional invitation message
6. Click **Invite**
7. **Note the user's email** - you'll need this for testing

#### Via PowerShell

```powershell
# Connect to Microsoft Graph
Connect-MgGraph -Scopes "User.Invite.All"

# Invite the user
$invitation = New-MgInvitation -InvitedUserEmailAddress "testuser@external.com" `
    -InvitedUserDisplayName "Test User - Kudu Access" `
    -InviteRedirectUrl "https://portal.azure.com" `
    -SendInvitationMessage:$true

Write-Host "User invited successfully!"
Write-Host "User Object ID: $($invitation.InvitedUser.Id)"
Write-Host "Invitation redemption URL: $($invitation.InviteRedeemUrl)"

# Save the ObjectId for later use
$testUserObjectId = $invitation.InvitedUser.Id
```

**Important**: Save the **User Object ID** - you'll need it for role assignments.

**Wait 5-10 minutes** for the invitation to propagate.

---

### Step 2: Test Initial Access (Should Fail)

This step verifies that the user has no access to Kudu before the custom role is assigned.

#### Test 2.1: Portal Access Check

1. Have the test user sign in to [Azure Portal](https://portal.azure.com)
2. Navigate to **Subscriptions** → Select your subscription
3. Navigate to **Resource Groups** → Select the resource group with your App Service
4. Try to find the App Service

**Expected Result**: ❌ The user likely cannot see the resource group or App Service (403 Forbidden or resource not visible)

#### Test 2.2: Assign Reader Role (for visibility)

To allow the user to see the App Service in the portal (needed for testing), assign the Reader role.

**For Guest/External Users** (recommended):

```powershell
# Set variables
$subscriptionId = "your-subscription-id"
$resourceGroupName = "your-resource-group"
$testUserObjectId = "xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"  # From Step 1

# If you don't have the ObjectId, get it:
# $testUserObjectId = (Get-AzADUser -Mail "testuser@external.com").Id

# Set context
Set-AzContext -SubscriptionId $subscriptionId

# Assign Reader role at resource group level using ObjectId
New-AzRoleAssignment `
    -ObjectId $testUserObjectId `
    -RoleDefinitionName "Reader" `
    -ResourceGroupName $resourceGroupName
```

**For Native Azure AD Users**:

```powershell
# Assign Reader role using email (SignInName)
New-AzRoleAssignment `
    -SignInName "user@yourdomain.com" `
    -RoleDefinitionName "Reader" `
    -ResourceGroupName $resourceGroupName
```

**Wait 5-10 minutes** for the role assignment to propagate.

#### Test 2.3: Verify Portal Visibility (Should Succeed)

1. Have the test user refresh the Azure Portal
2. Navigate to the resource group
3. Open the App Service

**Expected Result**: ✅ User can now see the App Service in the portal

#### Test 2.4: Attempt Kudu Access (Should Fail)

1. In the App Service, navigate to **Development Tools** → **Advanced Tools**
2. Click **Go** to open Kudu

**Expected Result**: ❌ One of the following:
- **403 Forbidden**: "You do not have permission to view this directory or page"
- **Authentication failure**: Unable to authenticate to Kudu
- **Error message**: Related to insufficient permissions

#### Test 2.5: Direct URL Access (Should Fail)

Have the test user navigate directly to:
```
https://<your-app-service-name>.scm.azurewebsites.net
```

**Expected Result**: ❌ Access denied with 403 Forbidden error

**Screenshot Checkpoint**: Capture the error message for documentation

---

### Step 3: Create and Assign the Custom Role

Now we'll create the custom Kudu access role and assign it to the test user.

#### Option A: Using PowerShell Script (Recommended)

Refer to the [README.md - PowerShell Script Usage](README.md#powershell-script-usage) section.

**For Guest/External Users** (recommended - use ObjectId):

```powershell
# Minimum permissions
.\New-KuduAccessRole.ps1 `
    -SubscriptionId "your-subscription-id" `
    -AssignToObjectId $testUserObjectId `
    -ResourceGroupName "your-resource-group" `
    -AppServiceName "your-app-service"

# Or with extended permissions
.\New-KuduAccessRole.ps1 `
    -SubscriptionId "your-subscription-id" `
    -AssignToObjectId $testUserObjectId `
    -ResourceGroupName "your-resource-group" `
    -AppServiceName "your-app-service" `
    -IncludeExtendedPermissions
```

**For Native Azure AD Users** (use email):

```powershell
# Using -AssignToUser with email
.\New-KuduAccessRole.ps1 `
    -SubscriptionId "your-subscription-id" `
    -AssignToUser "user@yourdomain.com" `
    -ResourceGroupName "your-resource-group" `
    -AppServiceName "your-app-service"
```

**Expected Output** (minimum permissions):
```
Already connected to Azure as your-admin@domain.com
Setting subscription context to: your-subscription-id
Creating custom role: App Service Kudu Access
Successfully created role: App Service Kudu Access

Role Details:
  Name: App Service Kudu Access
  Id: xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
  Description: Grants minimum permissions to access Kudu (Advanced Tools) for Azure App Services
  Permissions:
    - Microsoft.Web/sites/publish/Action

Assigning role...
  Scope: App Service - your-app-service
  Assigning to user: testuser@external.com
Successfully assigned role to user: testuser@external.com

Script completed successfully!
```

**Expected Output** (with extended permissions):
```
Role Details:
  Name: App Service Kudu Access (Extended)
  Description: Grants access to Kudu (Advanced Tools) with extended permissions for Azure App Services
  Permissions:
    - Microsoft.Web/sites/publish/Action
    - Microsoft.Web/sites/read
    - Microsoft.Web/sites/config/list/action
    - Microsoft.Web/sites/config/read
    - Microsoft.Web/sites/slots/read
    - Microsoft.Web/sites/slots/config/list/action
    - Microsoft.Web/sites/slots/config/read
    - Microsoft.Web/sites/slots/publish/Action
    - Microsoft.Resources/subscriptions/resourceGroups/read
```

#### Option B: Manual Portal Assignment

Refer to the [README.md - Manual Configuration via Azure Portal](README.md#manual-configuration-via-azure-portal) section for detailed steps.

**Summary**:
1. Create the custom role with the required permissions (see README.md)
2. Navigate to your App Service
3. Go to **Access control (IAM)**
4. Click **+ Add** → **Add role assignment**
5. Select **App Service Kudu Access** role
6. Add the test user
7. Complete the assignment

**Wait 5-10 minutes** for the role assignment to propagate through Azure.

---

### Step 4: Verify Custom Role Assignment

Before testing access, verify the role was assigned correctly.

#### Via PowerShell

```powershell
# For guest users (using ObjectId)
Get-AzRoleAssignment -ObjectId $testUserObjectId `
    -Scope "/subscriptions/$subscriptionId/resourceGroups/$resourceGroupName/providers/Microsoft.Web/sites/<app-service-name>"

# Or for native users (using email)
Get-AzRoleAssignment -SignInName "user@yourdomain.com" `
    -Scope "/subscriptions/$subscriptionId/resourceGroups/$resourceGroupName/providers/Microsoft.Web/sites/<app-service-name>"
```

**Expected Output**:
```
RoleAssignmentName : xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
RoleDefinitionName : App Service Kudu Access
RoleDefinitionId   : xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
Scope              : /subscriptions/.../Microsoft.Web/sites/your-app-service
DisplayName        : Test User - Kudu Access
SignInName         : testuser@external.com
ObjectType         : User
ObjectId           : xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
```

#### Via Azure Portal

1. Navigate to your **App Service**
2. Click **Access control (IAM)**
3. Click **Role assignments** tab
4. Search for the test user
5. Verify they have:
   - **Reader** role (on resource group or subscription)
   - **App Service Kudu Access** role (on the App Service)
   - Or **App Service Kudu Access (Extended)** if you used the `-IncludeExtendedPermissions` flag

---

### Step 5: Test Access with Custom Role (Should Succeed)

Now verify that the test user can access Kudu with the custom role.

#### Test 5.1: Portal Access to Kudu (Should Succeed)

1. Have the test user sign in to [Azure Portal](https://portal.azure.com)
   - **Note**: If already signed in, have them sign out and back in to refresh tokens
2. Navigate to the App Service
3. In the left menu under **Development Tools**, click **Advanced Tools**
4. Click **Go**

**Expected Result**: ✅ Kudu dashboard loads successfully showing:
- Environment information
- Debug console options
- REST API links
- Process explorer
- etc.

**Screenshot Checkpoint**: Capture the Kudu dashboard for documentation

#### Test 5.2: Direct URL Access (Should Succeed)

Have the test user navigate directly to:
```
https://<your-app-service-name>.scm.azurewebsites.net
```

**Expected Result**: ✅ Kudu site loads successfully

#### Test 5.3: Test Kudu Console (Should Succeed)

1. In Kudu, click **Debug console** → **CMD** or **PowerShell**
2. Navigate through the file system
3. Try basic commands like `dir` or `ls`

**Expected Result**: ✅ Console is accessible and functional

#### Test 5.4: Verify Limited Permissions (Should Fail)

Verify the user does NOT have excessive permissions:

1. In the Azure Portal, navigate to the App Service
2. Try to click **Configuration** → **Application settings**
3. Try to modify any settings

**Expected Result**: ❌ User can VIEW settings but CANNOT modify them (Read-only access)

Alternatively, try to restart the App Service:

1. Click **Overview**
2. Try to click **Restart**

**Expected Result**: ❌ Restart option is either disabled or fails with permission error

---

### Step 6: Test Different Scopes (Optional)

If you want to test different scope levels, repeat the assignment with different scopes:

#### Test 6.1: Remove Existing Assignment

```powershell
# Get the assignment (using ObjectId)
$assignment = Get-AzRoleAssignment -ObjectId $testUserObjectId `
    -RoleDefinitionName "App Service Kudu Access" `
    -Scope "/subscriptions/$subscriptionId/resourceGroups/$resourceGroupName/providers/Microsoft.Web/sites/<app-service-name>"

# Remove it
Remove-AzRoleAssignment -ObjectId $assignment.ObjectId `
    -RoleDefinitionName "App Service Kudu Access" `
    -Scope $assignment.Scope
```

#### Test 6.2: Assign at Resource Group Scope

```powershell
New-AzRoleAssignment `
    -ObjectId $testUserObjectId `
    -RoleDefinitionName "App Service Kudu Access" `
    -ResourceGroupName $resourceGroupName
```

**Test**: User should now have Kudu access to ALL App Services in the resource group.

#### Test 6.3: Assign at Subscription Scope

```powershell
New-AzRoleAssignment `
    -ObjectId $testUserObjectId `
    -RoleDefinitionName "App Service Kudu Access" `
    -Scope "/subscriptions/$subscriptionId"
```

**Test**: User should now have Kudu access to ALL App Services in the subscription.

---

## Test Results Summary

Document your test results in this table:

| Test Step | Description | Expected Result | Actual Result | Pass/Fail |
|-----------|-------------|-----------------|---------------|-----------|
| 2.1 | Initial portal access (no roles) | ❌ Cannot see resource | | |
| 2.3 | Portal access with Reader role | ✅ Can see App Service | | |
| 2.4 | Kudu access via portal (Reader only) | ❌ Access denied | | |
| 2.5 | Kudu direct URL (Reader only) | ❌ 403 Forbidden | | |
| 3 | Create and assign custom role | ✅ Role created and assigned | | |
| 4 | Verify role assignment | ✅ Assignment confirmed | | |
| 5.1 | Kudu portal access (with custom role) | ✅ Kudu loads | | |
| 5.2 | Kudu direct URL (with custom role) | ✅ Kudu loads | | |
| 5.3 | Kudu console access | ✅ Console works | | |
| 5.4 | Verify limited permissions | ❌ Cannot modify settings | | |

---

## Cleanup

After testing, clean up the test resources:

### Remove Role Assignments

```powershell
# Remove custom role assignment (using ObjectId)
Remove-AzRoleAssignment -ObjectId $testUserObjectId `
    -RoleDefinitionName "App Service Kudu Access" `
    -Scope "/subscriptions/$subscriptionId/resourceGroups/$resourceGroupName/providers/Microsoft.Web/sites/<app-service-name>"

# Remove Reader role assignment
Remove-AzRoleAssignment -ObjectId $testUserObjectId `
    -RoleDefinitionName "Reader" `
    -ResourceGroupName $resourceGroupName
```

### Remove Custom Role (Optional)

```powershell
# Only do this if you're done testing and want to remove the role definition
Remove-AzRoleDefinition -Name "App Service Kudu Access" -Force
```

### Remove Guest User (Optional)

1. Navigate to **Microsoft Entra ID** → **Users**
2. Find the test user
3. Click **Delete**

---

## Troubleshooting During Testing

### Issue: "PrincipalId cannot be null" or "Principal not found" when assigning roles

**Solution**: 
This typically occurs with guest/external users when using `-SignInName`. Use `-ObjectId` instead:

```powershell
# Get the user's ObjectId
$objectId = (Get-AzADUser -Mail "testuser@external.com").Id

# Or from Microsoft Graph
Connect-MgGraph
$objectId = (Get-MgUser -Filter "mail eq 'testuser@external.com'").Id

# Then use ObjectId for role assignments
New-AzRoleAssignment -ObjectId $objectId -RoleDefinitionName "Reader" -ResourceGroupName $resourceGroupName
```

### Issue: "Role assignments taking too long to propagate"

**Solution**: 
- Wait up to 15 minutes (in rare cases up to 30 minutes)
- Have the user sign out and back in to refresh their token
- Clear browser cache and cookies

### Issue: "Cannot create role definition - already exists"

**Solution**: 
The role may already exist from a previous test. Use:
```powershell
Get-AzRoleDefinition -Name "App Service Kudu Access"
```
If it exists, skip creation and proceed to assignment.

### Issue: "User can see Kudu but gets 'Failed to connect to the remote extension server'"

**Solution**: 
This is likely an App Service issue, not a permissions issue. Verify the App Service is running:
```powershell
Get-AzWebApp -ResourceGroupName $resourceGroupName -Name "<app-service-name>" | Select-Object State
```

### Issue: "User gets 404 on Kudu URL"

**Solution**: 
Verify the Kudu URL format is correct:
- Correct: `https://app-name.scm.azurewebsites.net`
- Incorrect: `https://app-name.azurewebsites.net/scm`

---

## Success Criteria

The test is successful when:

✅ User WITHOUT custom role cannot access Kudu (403 Forbidden)  
✅ Custom role is created with correct permissions  
✅ Role is successfully assigned to test user  
✅ User WITH custom role can access Kudu via portal  
✅ User WITH custom role can access Kudu via direct URL  
✅ User WITH custom role can use Kudu console  
✅ User CANNOT modify App Service settings (limited to Kudu access only)

---

## Additional Validation Tests

### Test: Deployment Slot Access

If your App Service has deployment slots:

1. Navigate to a deployment slot
2. Click **Advanced Tools** → **Go**

**Expected**: ✅ Access to slot's Kudu should work (custom role includes slot permissions)

### Test: Multiple App Services

If testing Resource Group or Subscription scope:

1. Navigate to a different App Service in scope
2. Attempt Kudu access

**Expected**: ✅ Access should work for all App Services in the assigned scope

### Test: Access Revocation

1. Remove the custom role assignment:
   ```powershell
   Remove-AzRoleAssignment -ObjectId $testUserObjectId `
       -RoleDefinitionName "App Service Kudu Access" `
       -Scope "/subscriptions/$subscriptionId/resourceGroups/$resourceGroupName/providers/Microsoft.Web/sites/<app-service-name>"
   ```
2. Wait 5 minutes
3. Have user try to access Kudu again

**Expected**: ❌ Access should be denied

---

## Notes for Production Use

- Always test in a non-production environment first
- Use the minimum permission role by default; only use extended permissions when necessary
- Use Azure AD groups for role assignments instead of individual users
- Implement Azure AD Privileged Identity Management (PIM) for just-in-time access
- Enable Azure Policy to monitor custom role assignments
- Regularly audit who has Kudu access using Access Reviews
- Consider using Conditional Access policies to require MFA for Kudu access
- Review Microsoft's official documentation: https://learn.microsoft.com/en-us/azure/app-service/resources-kudu

---

## Reference Documentation

- [Main README - PowerShell Script Usage](README.md#powershell-script-usage)
- [Main README - Manual Portal Configuration](README.md#manual-configuration-via-azure-portal)
- [Main README - Assigning the Role](README.md#assigning-the-role-to-a-user)
- [Azure RBAC Documentation](https://docs.microsoft.com/azure/role-based-access-control/)
- [Kudu GitHub Wiki](https://github.com/projectkudu/kudu/wiki)
