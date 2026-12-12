# Backstage templates

Self-service templates for [Backstage](https://backstage.io). A developer fills in a short form, the portal opens a pull request, and after the merge the resource exists and has an owner in the catalog. No tickets, and no cloud keys in the portal.

![Templates](docs/templates.png)

| Template | What you get |
|---|---|
| New service | A repository with a working Node.js, Python or Java service, tests, a container image and a catalog page |
| Kubernetes namespace | A namespace with limits, network rules and access for the team |
| Deploy an application | A container with autoscaling, health checks and an optional HTTPS address |
| Background worker | The same without an address, for example for messages from a queue |
| Scheduled job | A container that runs every night, hour or month |
| Change an application | A new version, a return to the old one, or another size |
| Connect a secret | Values from AWS Secrets Manager as environment variables |
| Preview environment | A temporary copy of an app that is deleted after the chosen number of days |
| API on Lambda | A function behind API Gateway, a repository with its code, and releases from GitHub Actions without keys |
| Application in ECS | A container without Kubernetes, with autoscaling, an HTTPS address and automatic return to the last good version |
| S3 bucket | Private encrypted storage with old versions of files |
| PostgreSQL database | RDS with encryption, backups and a password in Secrets Manager |
| SQS queue | An encrypted queue with a dead-letter queue |
| DynamoDB table | A key-value table that can be restored to any second of the last 35 days |
| Redis cache | ElastiCache with Valkey, encrypted, in the private network |
| Static website | A private bucket behind CloudFront, and a role for uploads from GitHub Actions |
| Secret | An empty secret. The value is entered in AWS, never in the portal |
| Access to AWS resources | Lets an application use the chosen buckets, queues, tables and secrets without keys |
| Remove a resource | A pull request that deletes everything the resource consists of |

![Order a bucket](docs/form.png)

## How it works

1. The template writes a few small files: a call of a Terraform module or Kubernetes manifests, and a catalog entity with the owner.
2. The files go as a pull request into your infrastructure repository. Its checks show what will change.
3. After the merge GitHub Actions runs Terraform, and Argo CD updates the cluster.
4. The catalog shows the new resource. "Remove a resource" knows its files from there.

![Give an application access](docs/access.png)

The rules live in the infrastructure repository, not in the forms. A bucket is always private and encrypted, a production database always has a standby copy and 30 days of backups. Small resources in development can be merged automatically. Access to data, public websites, changes and everything in production wait for a person.

## Try it without any accounts

Add the templates to `app-config.yaml`:

```yaml
catalog:
  locations:
    - type: url
      target: https://github.com/cyberbob61/backstage-templates/blob/main/catalog-info.yaml
      rules:
        - allow: [Location, Template]
    # Made-up resources, so that the forms have something to choose. Remove them later.
    - type: url
      target: https://github.com/cyberbob61/backstage-templates/blob/main/infrastructure/catalog/dev/namespace-demo.yaml
      rules:
        - allow: [Resource]
    - type: url
      target: https://github.com/cyberbob61/backstage-templates/blob/main/examples/resources.yaml
      rules:
        - allow: [Resource]
```

The templates belong to `group:default/platform`. Change `spec.owner` if you have no such group.

Until an infrastructure repository is set, nothing is published: a run only prints the files it made.

![A run without a repository](docs/run.png)

The actions come from `@backstage/plugin-scaffolder-backend-module-github`, a new Backstage app already has it. Checked with Backstage 1.57.4.

## Create real resources

1. Create a repository from the folder [`infrastructure`](infrastructure) and follow [its README](infrastructure/README.md). It has the Terraform modules, the cluster layout, checks and deployment.
2. Give the portal a GitHub token or a GitHub App that can open pull requests there and, for "New service", create repositories. Use a separate account, not a personal one.
3. Set the repository and replace the made-up resources with your catalog folder:

```yaml
integrations:
  github:
    - host: github.com
      token: ${GITHUB_TOKEN}

scaffolder:
  defaultEnvironment:
    parameters:
      infraRepo: github.com?owner=my-company&repo=infrastructure
      domain: apps.my-company.com

catalog:
  locations:
    - type: url
      target: https://github.com/my-company/infrastructure/blob/main/catalog/*/*.yaml
      rules:
        - allow: [Resource]
```

The addresses of apps in Kubernetes look like `<app>.<namespace>.<domain>` and expect an ingress controller and a cert-manager issuer with the name `letsencrypt`.

AWS resources cost money from the moment of the merge. The modules are a starting point: check the sizes, the region and the network before you use them.

## Sections on the page

The stock page and the [create-page](https://github.com/cyberbob61/backstage-modules/tree/main/plugins/create-page) module can group templates:

```yaml
app:
  extensions:
    - sub-page:scaffolder/templates:
        config:
          groups:
            - title: Services
              filter: { spec.type: service }
            - title: Kubernetes
              filter: { spec.type: { $in: [kubernetes, environment] } }
            - title: AWS
              filter: { spec.type: aws }
```

## Add your own template

Copy the closest folder in `templates`, change the form and the files, and add it to `catalog-info.yaml`. For a new kind of AWS resource add a module to `infrastructure/modules` too. Then run the tests, they need Node.js 22, Docker, Terraform and an app with the templates and the catalog from the first example:

```sh
node tests/run.mjs http://localhost:7007
```

They fill in every form, check the result with Terraform and kubeconform, build the images, and try to get forbidden changes past the automatic merge. Nothing is published.

## License

[Apache-2.0](LICENSE)
