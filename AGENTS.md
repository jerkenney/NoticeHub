# Development guidance

- Keep AlertCore independent of AppKit, UserNotifications and the platform delivery transport.
- Treat commands as untrusted input. Validate versions, identifiers, lengths and action enums.
- Never execute alert-supplied shell commands, arbitrary URLs, scripts or paths.
- Keep root/MDM orchestration separate from user-session notification delivery.
- Preserve the bundle ID and helper paths for existing installations. Use a separate identity to build a different distribution.
- Run Swift and Python tests. Include real build or packaging checks for builder changes, and distinguish those from live MDM verification.
- Never commit signing material, company/client profiles or notice payloads. Use fictional fixtures.
