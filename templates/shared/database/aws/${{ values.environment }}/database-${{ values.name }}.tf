# ${{ values.description }}
locals {
  database-${{ values.name }} = {
    engine = "${{ values.engine }}"
    name   = "${{ values.database }}"
    size   = "${{ values.size }}"
  }
}

# Nothing is created yet.
# TODO: a module for ${{ values.engine }} like ../../modules/postgres, with the values from above.
