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
| Release to production | The version that runs in development goes to production. Size and number of copies there stay the same |
| Restart an application | New copies with the same version, without a pause |
| Lock deployments | Pull requests that change the application do not pass the checks until the lock is removed |
| Connect a secret | Values from AWS Secrets Manager as environment variables |
| Preview environment | A temporary copy of an app that is deleted after the chosen number of days |
| Extend a preview environment | More days before the copy is deleted |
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
| Temporary access to AWS | One person reads or changes the chosen data for at most 14 days. The access ends by itself |
| Remove a resource | A pull request that deletes everything the resource consists of |

### The set of AWS Harmonix

[AWS Harmonix](https://github.com/awslabs/harmonix) was an open platform on Backstage, its support has ended. The 24 templates below keep its names and ideas. The code is our own and needs neither GitLab nor the rest of that platform. This project is not affiliated with AWS.

They are files `templates/<name>.yaml`. Some work, the others are a **starting point**: the form works, the files get your settings, and `TODO` marks what you have to write.

| Template | State |
|---|---|
| Environment providers: basic, ECS Fargate, ECS EC2, ECS Fargate (Terraform), EKS, existing EKS cluster, serverless, Gen AI | Starting point: a Terraform folder with the account, the region and your settings. The network and the cluster are a TODO |
| AWS Environment | Starting point: the environment and its providers in the catalog. Its Terraform settings and the choice in other forms are a TODO |
| AWS S3 Bucket, AWS Secret | Work, the same modules as above with fewer questions. Rotation, an own key and access from other accounts are a TODO |
| AWS RDS Database | PostgreSQL works. MySQL, MariaDB and Aurora are a TODO |
| ECS: Node.js web app, microservice, Terraform web app, Python Flask, Java Spring Boot | Work: a repository and a service in ECS. The Node.js and Python code has no Express or Flask yet |
| ECS and Kubernetes: Node.js with RDS | The app, the database and the access work. The connection in the code is a TODO |
| Kubernetes: Python Flask, Java Spring Boot | Work, the manifests are in the infrastructure repository. The Helm and Kustomize folders are a TODO |
| Serverless REST API (TypeScript) | Works, but the code is JavaScript. TypeScript and OpenAPI are a TODO |
| Serverless Generative AI RAG Implementation | Starting point: the API and the bucket for documents. The answers of the model are a TODO |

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
              filter: { $all: [{ spec.type: service }, { $not: { metadata.tags: { $contains: aws-app } } }] }
            - title: Kubernetes
              filter: { spec.type: { $in: [kubernetes, environment] } }
            - title: Change what is running
              filter: { spec.type: change }
            - title: AWS
              filter: { spec.type: { $in: [aws, resource] } }
            - title: AWS environments
              filter: { spec.type: { $in: [aws-environment-provider, aws-environment] } }
            - title: AWS example applications
              filter: { metadata.tags: { $contains: aws-app } }
```

## Add your own template

Copy the closest folder in `templates`, change the form and the files, and add it to `catalog-info.yaml`. For a new kind of AWS resource add a module to `infrastructure/modules` too. Then run the tests, they need Node.js 22, Docker, Terraform and an app with the templates and the catalog from the first example:

```sh
node tests/run.mjs http://localhost:7007
```

They fill in every form, the 24 from Harmonix included, check the result with Terraform and kubeconform, build the images, and try to get forbidden changes past the automatic merge. Nothing is published.

## License

[Apache-2.0](LICENSE)
