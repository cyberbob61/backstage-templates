# ${{ values.description }}
module "website-${{ values.name }}" {
  source      = "../../modules/static-website"
  name        = "${{ values.name }}"
  prefix      = local.prefix
  environment = local.environment
  owner       = "${{ values.owner }}"

  repository  = "${{ values.repository }}"
  single_page = ${{ "true" if values.singlePage else "false" }}
}

output "website-${{ values.name }}" {
  value = module.website-${{ values.name }}
}
