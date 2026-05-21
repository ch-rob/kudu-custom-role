# Azure App Service Kudu Access - Custom Role

This repository contains scripts and documentation for creating a custom Azure role that grants users access to Kudu (Advanced Tools) on Azure App Services.

## Overview

Kudu is the engine behind various Azure App Service features, including deployment, debugging, and site management. This custom role provides the minimum permissions required to access Kudu without granting full Contributor access to the App Service.

## Permissions Included

The custom role `App Service Kudu Access` provides two permission levels:

### Minimum Permissions (Default)

Based on [Microsoft's official documentation](https://learn.microsoft.com/en-us/azure/app-service/resources-kudu), the minimum permission required to access Kudu is:

- `Microsoft.Web/sites/publish/Action` - Access Kudu (Advanced Tools)

This single permission is sufficient to access the Kudu UI and use its core features.

### Extended Permissions (Optional)

When using the `-IncludeExtendedPermissions` flag, additional permissions are granted for enhanced functionality:

- `Microsoft.Web/sites/read` - View App Service properties
- `Microsoft.Web/sites/config/list/action` - List App Service configuration
- `Microsoft.Web/sites/config/read` - Read App Service configuration
- `Microsoft.Web/sites/slots/read` - View deployment slots
- `Microsoft.Web/sites/slots/config/list/action` - List deployment slot configuration
- `Microsoft.Web/sites/slots/config/read` - Read deployment slot configuration
- `Microsoft.Web/sites/slots/publish/Action` - Access Kudu for deployment slots
- `Microsoft.Resources/subscriptions/resourceGroups/read` - Read resource groups

Extended permissions allow users to view app configuration and access Kudu for deployment slots directly.

## PowerShell Script Usage

### Prerequisites

1. Azure PowerShell module installed:
   ```powershell
   Install-Module -Name Az -Scope CurrentUser -Repository PSGallery -Force
   ```

2. Appropriate permissions in Azure:
   - To create custom roles: `Owner` or `User Access Administrator` at subscription level
   - To assign roles: `Owner`, `User Access Administrator`, or `Role Based Access Control Administrator`

### Basic Usage

#### Create the role with minimum permissions (default)

```powershell
.\New-KuduAccessRole.ps1 -SubscriptionId "your-subscription-id"
```

#### Create the role with extended permissions

```powershell
.\New-KuduAccessRole.ps1 -SubscriptionId "your-subscription-id" -IncludeExtendedPermissions
```

#### Create and assign to a native Azure AD user

```powershell
.\New-KuduAccessRole.ps1 -SubscriptionId "your-subscription-id" -AssignToUser "user@contoso.com"
```

#### Create and assign to a guest/external user (recommended)

```powershell
# Get the user's ObjectId first
$objectId = (Get-AzADUser -Mail "guestuser@external.com").Id

# Then assign using ObjectId
.\New-KuduAccessRole.ps1 -SubscriptionId "your-subscription-id" -AssignToObjectId $objectId
```

#### Create the role and assign to a user (resource group scope)

```powershell
.\New-KuduAccessRole.ps1 `
    -SubscriptionId "your-subscription-id" `
    -AssignToUser "user@contoso.com" `
    -ResourceGroupName "MyResourceGroup"
```

#### Create the role and assign to a user (specific App Service)

```powershell
.\New-KuduAccessRole.ps1 `
    -SubscriptionId "your-subscription-id" `
    -AssignToUser "user@contoso.com" `
    -ResourceGroupName "MyResourceGroup" `
    -AppServiceName "MyAppService"
```

#### Assign to a service principal or managed identity

```powershell
.\New-KuduAccessRole.ps1 `
    -SubscriptionId "your-subscription-id" `
    -AssignToObjectId "service-principal-object-id"
```

## Manual Configuration via Azure Portal

### Creating the Custom Role

1. **Navigate to Subscriptions**
   - Open the [Azure Portal](https://portal.azure.com)
   - Search for "Subscriptions" in the top search bar
   - Select the subscription where you want to create the role

2. **Access IAM Settings**
   - In the left menu, click **Access control (IAM)**
   - Click **+ Add** at the top
   - Select **Add custom role**

3. **Configure Basic Settings**
   - **Custom role name**: `App Service Kudu Access`
   - **Description**: `Grants minimum permissions to access Kudu (Advanced Tools) for Azure App Services`
   - **Baseline permissions**: Start from scratch
   - Click **Next**

4. **Add Minimum Permission (Required)**
   - Click **+ Add permissions**
   - In the search box, type `Microsoft.Web`
   - Select **Microsoft Web Apps (Microsoft.Web)**
   - Add the following permission:
     - Under **sites**:
       - `publish/Action`
   - Click **Add**
   
   > **Note**: This single permission (`Microsoft.Web/sites/publish/Action`) is the minimum required to access Kudu, as documented in [Microsoft's official documentation](https://learn.microsoft.com/en-us/azure/app-service/resources-kudu).

5. **Add Extended Permissions (Optional)**
   
   If you want users to view app configuration and access slots, add these additional permissions:
   
   - Click **+ Add permissions** again
   - Search for `Microsoft.Web` and add:
     - Under **sites**:
       - `read`
       - `config/list/action`
       - `config/read`
     - Under **sites/slots**:
       - `read`
       - `config/list/action`
       - `config/read`
       - `publish/Action`
   - Click **Add**
   
   - Click **+ Add permissions** again
   - Search for `Microsoft.Resources`
   - Under **subscriptions/resourceGroups**:
       - `read`
   - Click **Add**

6. **Set Assignable Scopes**
   - The subscription will be automatically included
   - You can add specific resource groups or management groups if needed
   - Click **Next**

7. **Review and Create**
   - Review the JSON definition
   - Click **Create**

### Assigning the Role to a User

#### Option 1: Assign at Subscription Level

1. Navigate to your **Subscription**
2. Click **Access control (IAM)**
3. Click **+ Add** → **Add role assignment**
4. On the **Role** tab:
   - Search for `App Service Kudu Access`
   - Select the role
   - Click **Next**
5. On the **Members** tab:
   - Click **+ Select members**
   - Search for the user by name or email
   - Click **Select**
   - Click **Next**
6. On the **Review + assign** tab:
   - Review the settings
   - Click **Review + assign**

#### Option 2: Assign at Resource Group Level

1. Navigate to the **Resource Group** containing your App Service
2. Click **Access control (IAM)**
3. Follow steps 3-6 from Option 1

#### Option 3: Assign at App Service Level

1. Navigate to your **App Service**
2. In the left menu, click **Access control (IAM)**
3. Follow steps 3-6 from Option 1

## Verifying Access

After assigning the role, users can verify their access:

1. **Portal Access**
   - Navigate to the App Service in Azure Portal
   - In the left menu under **Development Tools**, click **Advanced Tools**
   - Click **Go** to open Kudu

2. **Direct URL Access**
   - Access Kudu directly at: `https://<app-service-name>.scm.azurewebsites.net`
   - Users will be prompted to authenticate

## Scope Considerations

### Subscription Scope
- Grants Kudu access to **all** App Services in the subscription
- Use when: Users need access across multiple resource groups

### Resource Group Scope
- Grants Kudu access to **all** App Services in a specific resource group
- Use when: Users should access all apps in a project/environment

### App Service Scope
- Grants Kudu access to a **single** App Service
- Use when: Users need access to one specific application
- Most secure option with principle of least privilege

## Troubleshooting

### Issue: "You do not have permission to view this directory or page"

**Solution**: Ensure the user has the role assigned and wait 5-10 minutes for permissions to propagate.

### Issue: "PrincipalId cannot be null" or "Principal not found" when assigning roles

**Solution**: This error occurs when trying to assign roles to guest/external users using `-SignInName` (email). Use `-AssignToObjectId` instead:

```powershell
# Get the user's ObjectId
$objectId = (Get-AzADUser -Mail "guestuser@external.com").Id

# Use ObjectId for assignment
.\New-KuduAccessRole.ps1 -SubscriptionId "your-sub-id" -AssignToObjectId $objectId -AppServiceName "myapp"
```

### Issue: Role creation fails with "insufficient privileges"

**Solution**: Verify you have `Owner` or `User Access Administrator` role at the subscription level.

### Issue: Cannot see the App Service in the portal

**Solution**: The user needs at least `Reader` role on the resource group or subscription to see resources in the portal. Add the built-in `Reader` role in addition to the custom Kudu role.

### Issue: Kudu access works but cannot see app in portal

**Solution**: The minimum permission role only grants Kudu access. Add the built-in `Reader` role to allow viewing the App Service in the portal:

```powershell
New-AzRoleAssignment -SignInName "user@contoso.com" -RoleDefinitionName "Reader" -Scope "/subscriptions/<subscription-id>/resourceGroups/<rg-name>"
```

Alternatively, recreate the role with extended permissions using the `-IncludeExtendedPermissions` flag.

## Security Considerations

1. **Minimum vs Extended Permissions**: By default, the script creates a role with only the minimum permission (`Microsoft.Web/sites/publish/Action`). This follows the principle of least privilege. Only use `-IncludeExtendedPermissions` if users need to view app configuration or work with deployment slots.

2. **Publishing Credentials**: This role grants access to publishing credentials, which can be used for deployment. Ensure this aligns with your security requirements.

3. **Kudu Console Access**: Users will have access to the Kudu console, which provides file system access and debugging capabilities.

4. **Least Privilege**: Assign the role at the most specific scope necessary (App Service > Resource Group > Subscription).

5. **Audit**: Regularly review role assignments using Azure Activity Logs and Access Reviews.

## Additional Resources

- [Azure Custom Roles Documentation](https://docs.microsoft.com/azure/role-based-access-control/custom-roles)
- [Kudu Wiki](https://github.com/projectkudu/kudu/wiki)
- [Azure App Service Documentation](https://docs.microsoft.com/azure/app-service/)

## License

This project is provided as-is for use in your Azure environments.
