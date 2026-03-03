# VPC 

resource "aws_vpc" "mudz-main" {
  cidr_block = "10.0.0.0/16"

tags = {
    Name = "eks-vpc"
  }
}

# Public Subnet1 keepint it highly available 
resource "aws_subnet" "public1" {
  vpc_id            = aws_vpc.mudz-main.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "us-east-1a"

  tags = {
    Name = "eks-public-subnet-1"
  }
}

# Public Subnet2 keepint it highly available
resource "aws_subnet" "public2" {
  vpc_id            = aws_vpc.mudz-main.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "us-east-1b"      

tags = {
    Name = "eks-public-subnet-2"
  }
}

# Internet Gateway
resource "aws_internet_gateway" "gw" {
  vpc_id            = aws_vpc.mudz-main.id
  
tags = {
    Name = "EKS-Internet-Gateway"
  }
}

# Private subnet  keeping it highly available

resource "aws_subnet" "private1" {
  vpc_id            = aws_vpc.mudz-main.id
  cidr_block        = "10.0.3.0/24"
  availability_zone = "us-east-1a"

  tags = {
    Name = "eks-private-subnet-1"
  }
}

# Private subnet 2 keeping it highly available
resource "aws_subnet" "private2" {
  vpc_id            = aws_vpc.mudz-main.id
  cidr_block        = "10.0.4.0/24"
  availability_zone = "us-east-1b"

  tags = {
    Name = "eks-private-subnet-2"
  }
}

# Public Route table 
resource "aws_route_table" "mudz-public" {
  vpc_id = aws_vpc.mudz-main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.gw.id
  }

  tags = {
    Name = "eks-public-route-table"
  }
}

# Associate public subnets with the public route table
resource "aws_route_table_association" "public1" {
  subnet_id      = aws_subnet.public1.id
  route_table_id = aws_route_table.mudz-public.id
}

resource "aws_route_table_association" "public2" {
  subnet_id      = aws_subnet.public2.id
  route_table_id = aws_route_table.mudz-public.id
}

# private Route table
resource "aws_route_table" "mudz-private" {
  vpc_id = aws_vpc.mudz-main.id

  tags = {
    Name = "eks-private-route-table"
  }
}

# private route table association
resource "aws_route_table_association" "private1" {
  subnet_id      = aws_subnet.private1.id
  route_table_id = aws_route_table.mudz-private.id
}

resource "aws_route_table_association" "private2" {
  subnet_id      = aws_subnet.private2.id
  route_table_id = aws_route_table.mudz-private.id
}   

#  NAT Gateway for private subnets to access the internet

# 1. Elastic IP for NAT Gateway
resource "aws_eip" "nat_eip" {
  domain = "vpc"
  tags = {
    Name = "EKS-nat-eip"
  }
}

# 2. NAT Gateway in an existing public subnet
resource "aws_nat_gateway" "nat_gw" {
  allocation_id = aws_eip.nat_eip.id
  subnet_id     = aws_subnet.public1.id # existing public subnet ID
   
    tags = {
    Name = "private-nat-gateway"
  }
}

# 3. Add route to existing private route table
resource "aws_route" "private_nat_route" {
  route_table_id         = aws_route_table.mudz-private.id  # existing private route table ID
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.nat_gw.id
}

# EKS Security Group 
resource "aws_security_group" "eks_cluster_sg" {
  name        = "eks-cluster-sg"
  description = "Security group for EKS cluster"
  vpc_id      = aws_vpc.mudz-main.id

  ingress {
    description = "Allow HTTPS traffic from anywhere & Allow pods and nodes to communicate with cluster"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]             
  }
  # Allow all outbound traffic (recommended)
  egress {
    description = "Allow all outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
tags = {
    Name = "eks-cluster-security-group"
  }
}

# EKS Cluster Code 

resource "aws_eks_cluster" "EKS-cluster" {
  name = "eks-cluster"

  access_config {
    authentication_mode = "API"
  }

  role_arn = aws_iam_role.EKS-cluster-role.arn
  version  = "1.31"

  vpc_config {
    subnet_ids = [aws_subnet.private1.id,aws_subnet.private2.id]
    security_group_ids = [aws_security_group.eks_cluster_sg.id]
  }

  tags = {
    Name = "MUDZ-eks-cluster"
  }
}

# 1. IAM Role for EKS Cluster
#This role is assumed by the EKS control plane to manage AWS resources 
#like ELB, CloudWatch, and VPC networking.

resource "aws_iam_role" "EKS-cluster-role" {
  name = "eks-cluster-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "sts:AssumeRole",
          "sts:TagSession"
        ]
        Effect = "Allow"
        Principal = {
          Service = "eks.amazonaws.com"
        }
      },
    ]
  })
}

# Attach required managed policies
resource "aws_iam_role_policy_attachment" "eks_cluster_attach" {
  role       = aws_iam_role.EKS-cluster-role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
}

resource "aws_iam_role_policy_attachment" "eks_service_attach" {
  role       = aws_iam_role.EKS-cluster-role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSServicePolicy"
}

# Node Group 

resource "aws_eks_node_group" "worker_nodes" {
  cluster_name    = aws_eks_cluster.EKS-cluster.name   # your EKS cluster
  node_group_name = "Mudz-node-group"
  node_role_arn   = aws_iam_role.eks_node_role.arn

  subnet_ids = [
    aws_subnet.private1.id, 
    aws_subnet.private2.id
  ]

  scaling_config {
    desired_size = 2
    min_size     = 1
    max_size     = 3
  }

  instance_types = ["t3.medium"]

  

  tags = {
    Name = "MUDZ-node-group"
  }
}

# 1. IAM Role for EKS Node Group
# This role is assumed by the EC2 instances in the node group to interact with AWS services 

resource "aws_iam_role" "eks_node_role" {
  name = "eks-node-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      },
    ]
  })
}

# Allow nodes to join the EKS cluster
resource "aws_iam_role_policy_attachment" "worker_attach1" {
  role       = aws_iam_role.eks_node_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy"
}

# Allow nodes to pull container images from ECR
resource "aws_iam_role_policy_attachment" "worker_attach2" {
  role       = aws_iam_role.eks_node_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
}

# Allow networking (CNI) operations for the nodes
resource "aws_iam_role_policy_attachment" "worker_attach3" {
  role       = aws_iam_role.eks_node_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy"
}



#EKS cluster Access 

resource "aws_eks_access_entry" "khanm07" {
  cluster_name  = aws_eks_cluster.EKS-cluster.name
  principal_arn = "arn:aws:iam::175959038552:user/khanm07"
  type           = "STANDARD"
}

resource "aws_eks_access_policy_association" "khanm07_admin" {
  cluster_name  = aws_eks_cluster.EKS-cluster.name
  principal_arn = aws_eks_access_entry.khanm07.principal_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }
}