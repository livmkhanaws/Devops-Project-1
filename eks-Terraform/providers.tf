terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.0"
    }
  }
}

# Configure the AWS Provider
provider "aws" {
  region = "us-east-1"
}

# kubernetes provider configuration will be added after the EKS cluster is created

provider "kubernetes" {
  host                   = aws_eks_cluster.EKS-cluster.endpoint
  cluster_ca_certificate = base64decode(aws_eks_cluster.EKS-cluster.certificate_authority[0].data)
  token                  = data.aws_eks_cluster_auth.main.token
}
  