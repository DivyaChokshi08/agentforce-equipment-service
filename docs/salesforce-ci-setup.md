# Salesforce CI validation setup

This repository uses two separate validation layers.

| Workflow | Trigger | What it proves |
|---|---|---|
| `Salesforce source validation` | Push / pull request | Project JSON is valid, metadata XML is well formed, and required source files exist |
| `Salesforce org validation` | Manual dispatch | Salesforce accepts a validation-only deployment and executes local Apex tests in the selected org |

The org-validation workflow is deliberately **manual**. Pull-request workflows do not receive Salesforce credentials, and no auth URL or access token is stored in the repository.

## One-time GitHub setup

1. In the repository, open **Settings → Environments** and create an environment named `salesforce-validation`.
2. Add required reviewers to the environment if available on the repository's plan. This creates an approval gate before the job can access its secrets.
3. Add these environment **secrets**:
   - `SF_CLIENT_ID`: Consumer Key / Client ID of the Salesforce OAuth application configured for JWT bearer flow.
   - `SF_USERNAME`: Dedicated Salesforce CI username.
   - `SF_JWT_KEY`: PEM private key matching the public certificate uploaded to the OAuth application.
4. Add this environment **variable**:
   - `SF_INSTANCE_URL`: `https://login.salesforce.com` for a Developer Edition / production login, `https://test.salesforce.com` for a sandbox, or the approved My Domain login URL.
5. In Salesforce, configure a dedicated integration user and an OAuth app for JWT bearer flow. Upload the matching public certificate, enable the JWT bearer flow, and pre-authorize only that integration user. Grant only the permissions needed to validate and run tests in the target org.
6. Keep the private key outside the repository. Never paste a JWT private key, access token, or Salesforce auth URL into a chat, issue, commit, or workflow log.

Use a non-production Developer Edition or sandbox first. A scratch org can be used only if the authentication and org-lifecycle strategy is configured for it; this workflow does not create or delete scratch orgs.

## Run the validation

1. Open **Actions → Salesforce org validation**.
2. Select **Run workflow**.
3. Choose the branch containing the change you want to validate.
4. Approve the protected environment if an approval gate is configured.
5. Review the deployment validation and Apex test output.

The command is validation-only:

```bash
sf project deploy validate --target-org ci --test-level RunLocalTests --wait 60
```

It does not deploy the change to the org. A successful run means the selected metadata passed Salesforce's deployment validation and the selected local tests passed in that org. It does not prove that an Agentforce topic, Data Cloud mapping, external endpoint, or end-user experience is fully configured.

## Safe credential rotation

If a key is exposed, revoke the associated OAuth app/session or certificate according to your Salesforce security process, generate a new key pair, update the GitHub environment secret, and verify the old credential can no longer authenticate. Do not reuse the previously exposed Salesforce CLI auth URL.

## Troubleshooting

- **JWT audience / login error:** confirm `SF_INSTANCE_URL` matches the org type and the JWT audience expected by Salesforce.
- **Invalid signature:** verify the private key corresponds to the certificate uploaded to the OAuth app; preserve PEM newlines in the GitHub secret.
- **User not approved:** pre-authorize the dedicated CI user in the OAuth app and confirm the app's permitted users policy.
- **Insufficient access:** grant only the metadata and test permissions required by the deployment; do not solve this by using a personal administrator account.
- **Test or metadata failure:** inspect the Salesforce deployment details and fix the source or org configuration. Do not bypass failing tests for a portfolio demo.

## Important limitations

- This workflow runs only when manually dispatched; it does not expose credentials to pull-request code.
- It performs a validation-only deployment and does not promote or deploy to production.
- The source-validation workflow remains credential-free.
- CI has not been executed against a Salesforce org until a maintainer configures the protected environment and runs it.
