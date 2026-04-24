# STAGE 1: AWS Load Balancer Controller
# Must be fully ready before cert-manager and ingress-nginx are deployed,
# because its mutating webhook intercepts Service creation.

module "eks_addons_alb" {
  source  = "aws-ia/eks-blueprints-addons/aws"
  version = "~> 1.0"

  cluster_name      = module.trip_app_eks.cluster_name
  cluster_endpoint  = module.trip_app_eks.cluster_endpoint
  cluster_version   = module.trip_app_eks.cluster_version
  oidc_provider_arn = module.trip_app_eks.oidc_provider_arn

  # AWS LOAD BALANCER CONTROLLER
  enable_aws_load_balancer_controller = true
  aws_load_balancer_controller = {
    most_recent = true
    namespace   = "kube-system"

    set = [
      {
        name  = "vpcId"
        value = module.vpc.vpc_id
      },
      {
        name  = "region"
        value = var.aws_region
      }
    ]
  }

  depends_on = [module.trip_app_eks]
}

# STAGE 2: Remaining addons — depend on ALB controller being ready

module "eks_addons" {
  source  = "aws-ia/eks-blueprints-addons/aws"
  version = "~> 1.0"

  cluster_name      = module.trip_app_eks.cluster_name
  cluster_endpoint  = module.trip_app_eks.cluster_endpoint
  cluster_version   = module.trip_app_eks.cluster_version
  oidc_provider_arn = module.trip_app_eks.oidc_provider_arn

  # CERT-MANAGER - SSL Certificate Management
  enable_cert_manager = true
  cert_manager = {
    most_recent = true
    namespace   = "cert-manager"
  }

  # NGINX INGRESS CONTROLLER - Load Balancing and Routing
  enable_ingress_nginx = true
  ingress_nginx = {
    most_recent = true
    namespace   = "ingress-nginx"

    set = [
      {
        name  = "controller.service.type"
        value = "LoadBalancer"
      },
      {
        name  = "controller.service.externalTrafficPolicy"
        value = "Local"
      },
      {
        name  = "controller.resources.requests.cpu"
        value = "100m"
      },
      {
        name  = "controller.resources.requests.memory"
        value = "128Mi"
      },
      {
        name  = "controller.resources.limits.cpu"
        value = "200m"
      },
      {
        name  = "controller.resources.limits.memory"
        value = "256Mi"
      }
    ]

    # AWS Load Balancer specific annotations
    set_sensitive = [
      {
        name  = "controller.service.annotations.service\\.beta\\.kubernetes\\.io/aws-load-balancer-scheme"
        value = "internet-facing"
      },
      {
        name  = "controller.service.annotations.service\\.beta\\.kubernetes\\.io/aws-load-balancer-type"
        value = "nlb"
      },
      {
        name  = "controller.service.annotations.service\\.beta\\.kubernetes\\.io/aws-load-balancer-nlb-target-type"
        value = "instance"
      },
      {
        name  = "controller.service.annotations.service\\.beta\\.kubernetes\\.io/aws-load-balancer-health-check-path"
        value = "/healthz"
      },
      {
        name  = "controller.service.annotations.service\\.beta\\.kubernetes\\.io/aws-load-balancer-health-check-port"
        value = "10254"
      },
      {
        name  = "controller.service.annotations.service\\.beta\\.kubernetes\\.io/aws-load-balancer-health-check-protocol"
        value = "HTTP"
      }
    ]
  }

  # OPTIONAL: MONITORING STACK
  enable_kube_prometheus_stack = var.enable_monitoring
  kube_prometheus_stack = {
    most_recent = true
    namespace   = "monitoring"
  }

  depends_on = [module.eks_addons_alb]
}

# ──────────────────────────────────────────────────────────────────────────────
# NOTE: EBS CSI DRIVER — NOT NEEDED WITH EKS AUTO MODE
#
# EKS Auto Mode has a built-in EBS provisioner (ebs.csi.eks.amazonaws.com).
# Installing the standalone aws-ebs-csi-driver addon causes topology key
# conflicts: Auto Mode nodes register under ebs.csi.eks.amazonaws.com/zone
# but the standalone driver looks for topology.ebs.csi.aws.com/zone → PVC
# stuck in ProvisioningFailed.
#
# The StorageClass in k8s/ebs-storageclass.yaml uses ebs.csi.eks.amazonaws.com
# which routes to Auto Mode's built-in provisioner. No addon needed.
# ──────────────────────────────────────────────────────────────────────────────
