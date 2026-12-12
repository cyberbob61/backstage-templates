# ${{ values.name }}

${{ values.description }}

Runs in AWS Lambda behind an API Gateway.

## Test

```sh
${{ "npm test" if values.language == "node" else "python -m unittest" }}
```

## Release

Every push to `main` tests the code and puts it into development. To release to production, start the Deploy workflow by hand and choose `prod`.

The workflow needs the role from the Terraform output `deploy_role`. Put its ARN into the repository variable `AWS_DEPLOY_ROLE_DEV` or `AWS_DEPLOY_ROLE_PROD`. Until then it only runs the tests. For another region than `eu-central-1` add the variable `AWS_REGION`.

A function in production is ordered in the portal once more, with this repository as the existing one.
