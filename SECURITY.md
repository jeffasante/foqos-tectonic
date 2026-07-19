# Security policy

## Reporting a problem

Do not open a public issue for a security problem. Send a private report to the maintainer using the contact address listed in the repository profile.

Include the affected version, platform, a minimal LaTeX document that reproduces the problem, and any relevant compiler output. Do not include private documents or application data.

## Security model

The compiler runs native code inside the application process. Shell escape and runtime package downloads are disabled, but LaTeX input should still be treated as untrusted. Applications should use timeouts, limit document size, serialize compilation, and compile only inside sandbox-controlled directories.
