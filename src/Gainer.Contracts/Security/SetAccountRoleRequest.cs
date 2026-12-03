namespace Gainer.Contracts.Security;

/// <summary>Grants or revokes the admin role of an active account.</summary>
public sealed record SetAccountRoleRequest(bool IsAccountOperator);
