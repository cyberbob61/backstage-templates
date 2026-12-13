# ${{ values.name }}

${{ values.description }}

## Run

{% if values.language == "node" -%}
```sh
npm start
npm test
```
{%- elif values.language == "java" -%}
```sh
mvn spring-boot:run
mvn test
```
{%- else -%}
```sh
python -m app
python -m unittest
```
{%- endif %}

The service listens on the port from the `PORT` variable, 8080 by default. `/healthz` answers when it is ready.

## Release

Every push to `main` builds an image with the commit in its tag and moves the tag `main`. A Git tag like `v1.2.0` adds an image tag `1.2.0`. Put the new tag into the deployment in the infrastructure repository to release it.
