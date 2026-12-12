# Infrastructure

Everything that people order in the developer portal. The portal opens a pull request here, and after the merge the resource is created.

| Folder | What is inside |
|---|---|
| `aws/<environment>` | One file per resource. Each one calls a module with a few values |
| `modules` | The rules: encryption, backups, private access, tags, sizes |
| `kubernetes/<environment>/<name>` | One folder per namespace, deployed by Argo CD |
| `catalog` | Entities for the Backstage catalog: what exists, who owns it and which files it consists of |
| `scripts` | Checks for pull requests and the clean-up of old previews |

## Set up

1. Replace `CHANGE-ME` in `aws/*/settings.tf` and `argocd/applications.yaml`. Check the region and the network tags.
2. Create the S3 bucket for the Terraform state.
3. Create two IAM roles for GitHub Actions ([how to](https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws)): a read-only one for plans and one that creates resources. Put their ARNs into the repository variable `AWS_PLAN_ROLE` and the environment variable `AWS_APPLY_ROLE`.
4. Create the GitHub environments `dev` and `prod`, and add required reviewers to `prod`.
5. Register the clusters in Argo CD as `dev`, `prod` and `preview`, then apply `argocd/applications.yaml`. Put the label `platform/ingress: "true"` on the namespace of your ingress controller.
6. Protect the `main` branch and require the Check workflow.

Without steps 2 to 5 the portal can already open pull requests, but nothing is created.

## Merge without waiting

Small new resources in `dev` and `preview` can be merged automatically. `scripts/review.mjs` decides which ones are simple: only new files, only calls of the modules, no large sizes. Everything else waits for a person. The steps to turn it on are in `.github/workflows/auto-merge.yml`.

## Delete

Use the template "Remove a resource". It deletes the files of the resource in a pull request. Some things are protected on purpose:

- An S3 bucket must be empty.
- A database leaves a last snapshot. In `prod` turn off `deletion_protection` in AWS first.
- A namespace can be removed only after its applications.
