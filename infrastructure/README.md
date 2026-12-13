# Infrastructure

Everything that people order in the developer portal. The portal opens a pull request here, and after the merge the resource is created.

| Folder | What is inside |
|---|---|
| `aws/<environment>` | One file per resource. Each one calls a module with a few values |
| `platform/<name>` | Networks and clusters, each with its own Terraform state. A starting point with TODO, the workflows do not run it |
| `modules` | The rules: encryption, backups, private access, tags, sizes |
| `kubernetes/<environment>/<name>` | One folder per namespace, deployed by Argo CD |
| `catalog` | Entities for the Backstage catalog: what exists, who owns it and which files it consists of |
| `scripts` | Checks for pull requests the locks, and the clean-up of old previews and temporary access |

## Set up

1. Replace `CHANGE-ME` in `aws/*/settings.tf` and `argocd/applications.yaml`. Check the region and the network tags.
2. Create the S3 bucket for the Terraform state. Set `cluster` in `aws/*/settings.tf` to the name of your EKS cluster.
3. Create two IAM roles for GitHub Actions ([how to](https://docs.github.com/en/actions/how-tos/secure-your-work/security-harden-deployments/oidc-in-aws)): a read-only one for plans and one that creates resources. Put their ARNs into the repository variable `AWS_PLAN_ROLE` and the environment variable `AWS_APPLY_ROLE`.
4. Create the GitHub environments `dev` and `prod`, and add required reviewers to `prod`.
5. Install [External Secrets Operator](https://external-secrets.io) and the EKS Pod Identity Agent in the clusters, then apply `argocd/secret-store.yaml`. Only the templates with secrets and access to AWS need them.
6. Only for applications in ECS: create an ECS cluster and an Application Load Balancer with an HTTPS listener on port 443, point `*.<domain>` to it, and write their names and the domain into `ecs` in `aws/*/settings.tf`. A private registry such as `ghcr.io` also needs a secret with its login ([how to](https://docs.aws.amazon.com/AmazonECS/latest/developerguide/private-auth.html)).
7. Only for static websites and Lambda: the GitHub OIDC provider from step 3 must be in the same AWS account, their repositories use it to upload files and code.
8. Register the clusters in Argo CD as `dev`, `prod` and `preview`, then apply `argocd/applications.yaml`. Put the label `platform/ingress: "true"` on the namespace of your ingress controller.
9. Protect the `main` branch and require the Check workflow. Also require branches to be up to date, otherwise an old request can pass by a new lock.
10. Only for temporary access to AWS: people must sign in through IAM Identity Center, and their permission set must allow `sts:AssumeRole` for `arn:aws:iam::*:role/*-temp-*`.

Without steps 2 to 8 and 10 the portal can already open pull requests, but nothing is created.

## Merge without waiting

Small new resources in `dev` and `preview` can be merged automatically. `scripts/review.mjs` decides which ones are simple: only new files, only calls of the listed modules, no large sizes. Access to data, connected secrets, public websites, Lambda, ECS and changes of existing resources always wait for a person. Anyone who can open the portal can order for any team, so keep this in mind before you turn it on. The steps to turn it on are in `.github/workflows/auto-merge.yml`.

## Lock an application

The template "Lock deployments" adds a file `catalog/<environment>/lock-<application>.yaml`. While it is in `main`, the Check workflow refuses pull requests that change the files of this application. The lock does not stop the workflow of a Lambda function or changes of its secrets and access. Delete the file or use "Remove a resource" to unlock.

## Delete

Use the template "Remove a resource". It deletes the files of the resource in a pull request. Some things are protected on purpose:

- An S3 bucket must be empty.
- A database leaves a last snapshot. In `prod` turn off `deletion_protection` in AWS first.
- For a provider or an environment run `terraform destroy` in its folder first: without the folder Terraform does not know what to delete.
- A namespace can be removed only after its applications, and a resource only after the access to it. The checks say what to remove first.
