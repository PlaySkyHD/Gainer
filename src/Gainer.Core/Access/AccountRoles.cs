namespace Gainer.Core.Access;

/// <summary>Identity role names of the two privileged account kinds.</summary>
public static class AccountRoles
{
    /// <summary>
    /// The operator of the server and its infrastructure. Only the server-side provisioning command grants it; no API
    /// reads, grants or revokes it.
    /// </summary>
    public const string Owner = "AccountOwner";

    /// <summary>An admin of the account management. Admins grant and revoke it for active accounts.</summary>
    public const string Operator = "AccountOperator";
}
