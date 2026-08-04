// Error envelope matches docs/12-api-specifications.md §9.

export class ApiError extends Error {
  constructor(
    public statusCode: number,
    public code: string,
    message: string
  ) {
    super(message);
  }
}

export const Errors = {
  invalidCredentials: () =>
    new ApiError(401, "INVALID_CREDENTIALS", "Email or password is incorrect."),
  emailTaken: () =>
    new ApiError(409, "EMAIL_TAKEN", "An account with this email already exists."),
  weakPassword: () =>
    new ApiError(
      400,
      "WEAK_PASSWORD",
      "Password must be at least 10 characters."
    ),
  unauthorized: () =>
    new ApiError(401, "UNAUTHORIZED", "A valid access token is required."),
  deviceRevoked: () =>
    new ApiError(401, "DEVICE_REVOKED", "This device's session has been revoked."),
  invalidRefreshToken: () =>
    new ApiError(401, "INVALID_REFRESH_TOKEN", "Refresh token is invalid or expired."),
  notFound: (what: string) => new ApiError(404, "NOT_FOUND", `${what} not found.`),
  forbidden: (what: string) =>
    new ApiError(403, "FORBIDDEN", `You do not have access to this ${what}.`),
  unknownEntity: (entity: string) =>
    new ApiError(400, "UNKNOWN_ENTITY", `Unknown sync entity: ${entity}`),
  validation: (message: string) => new ApiError(400, "VALIDATION_ERROR", message),

  stepUpRequired: () =>
    new ApiError(
      401,
      "STEP_UP_REQUIRED",
      "A fresh biometric/PIN check is required for this action."
    ),
  deviceKeyNotRegistered: () =>
    new ApiError(
      400,
      "DEVICE_KEY_NOT_REGISTERED",
      "This device has not registered a Vault step-up key yet."
    ),
  challengeInvalid: () =>
    new ApiError(401, "CHALLENGE_INVALID", "Step-up challenge is invalid, expired, or already used."),
  signatureInvalid: () =>
    new ApiError(401, "SIGNATURE_INVALID", "Step-up challenge signature verification failed."),
  fileTooLarge: (maxBytes: number) =>
    new ApiError(413, "FILE_TOO_LARGE", `File exceeds the ${maxBytes}-byte limit.`),
  documentHasNoFile: () =>
    new ApiError(404, "DOCUMENT_HAS_NO_FILE", "This document has no uploaded file yet."),
};
