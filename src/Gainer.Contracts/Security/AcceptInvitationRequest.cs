using System.ComponentModel.DataAnnotations;

namespace Gainer.Contracts.Security;

/// <summary>Activates the account bound to a valid single-use invitation.</summary>
/// <param name="Token">The invitation token from the link.</param>
/// <param name="Password">The account's first password.</param>
/// <param name="StartSession">
/// When true, the answer is 200 with the token pair of a new device session, as after a sign-in; otherwise 204.
/// </param>
/// <param name="DeviceName">Name of the signing-in device; only used with <paramref name="StartSession"/>.</param>
public sealed record AcceptInvitationRequest(
    [Required, StringLength(256, MinimumLength = 1)] string Token,
    [Required, StringLength(256)] string Password,
    bool StartSession = false,
    [StringLength(100)] string? DeviceName = null);
