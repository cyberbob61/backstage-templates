# ${{ values.description }}
module "sqs-${{ values.name }}" {
  source      = "../../modules/sqs-queue"
  name        = "${{ values.name }}"
  prefix      = local.prefix
  environment = local.environment
  owner       = "${{ values.owner }}"

  fifo               = ${{ "true" if values.fifo else "false" }}
  processing_seconds = ${{ values.processingSeconds }}
}
