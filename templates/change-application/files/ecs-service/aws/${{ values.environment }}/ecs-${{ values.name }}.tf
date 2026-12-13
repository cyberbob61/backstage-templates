# ${{ values.name }} in ECS
module "ecs-${{ values.name }}" {
  source      = "../../modules/ecs-service"
  name        = "${{ values.name }}"
  environment = local.environment
  owner       = "${{ values.owner }}"
  network     = local.network
  ecs         = local.ecs

  image        = "${{ values.image }}"
  port         = ${{ values.port }}
  health_path  = "${{ values.healthPath }}"
  size         = "${{ values.size }}"
  max_replicas = ${{ values.maxReplicas }}
  {%- if values.restart %}
  restart      = "${{ values.restart }}"
  {%- endif %}
}

output "ecs-${{ values.name }}" {
  value = module.ecs-${{ values.name }}.info
}
