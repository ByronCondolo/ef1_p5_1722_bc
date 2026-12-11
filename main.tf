# Configuracion del proveedor AWS
provider "aws" {
      region = "us-east-1"
}     


resource "aws_security_group" "SG-ELB" {
      name = "SG-ELB"
      description = "para instancias para el load"
      vpc_id = "vpc-0d525517771575651"
}


resource "aws_security_group" "SG-EC2" {
      name = "SG-EC2"
      description = "para el load balancing"
      vpc_id = "vpc-0d525517771575651"
}

#regla de entrada para ec2
resource "aws_vpc_security_group_ingress_rule" "sgr_instancias_elb" {
      security_group_id = aws_security_group.SG-EC2.id
      from_port = 80
      to_port = 80
      ip_protocol = "tcp"
      referenced_security_group_id = aws_security_group.SG-ELB.id
}

#regla de entrada para ec2
resource "aws_vpc_security_group_ingress_rule" "sgr_instancias_elb_2" {
      security_group_id = aws_security_group.SG-EC2.id
      ip_protocol = "tcp"
      from_port = 22
      to_port = 22
      cidr_ipv4 =  "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "sgr_instancias_elb_rules" {
    security_group_id = aws_security_group.SG-EC2.id
    ip_protocol       = "-1"
    cidr_ipv4         = "0.0.0.0/0"
}


resource "aws_vpc_security_group_ingress_rule" "name" {
      security_group_id = aws_security_group.SG-ELB.id
      ip_protocol = "tcp"
      from_port = 80
      to_port = 80
      cidr_ipv4 =  "0.0.0.0/0"  
}
# SALIDA 
# http
resource "aws_vpc_security_group_egress_rule" "sgr-http-ebl_rules" {
      security_group_id = aws_security_group.SG-ELB.id
      ip_protocol = "tcp"
      from_port = 80
      to_port = 80
      referenced_security_group_id = aws_security_group.SG-EC2.id
}

# No se requiere para as reglas de salida
resource "aws_instance" "mi_instancia_2" {
      ami = "ami-0c230065b91270bc6"
      instance_type = "t2.medium"
      key_name = "mi-primera-llaves-bc" 
      count = 3 
      tags = {
      Name = "EC2-${count.index + 1}" 
      }
      vpc_security_group_ids = [aws_security_group.SG-EC2.id] 
      user_data = <<-USER_DATA
      #!/bin/bash

      # Actualizar e instalar Apache
      dnf update -y
      dnf install -y httpd
      dnf install -y git 

      git clone https://github.com/edison-89/app-web-cloud.gi


      # Habilitar e iniciar Apache
      systemctl enable --now httpd

      

      USER_DATA
}

resource "aws_lb" "mi-alb-terraform" {
      name = "mi-alb-desde-terraform"
      internal = false
      load_balancer_type = "application"
      ip_address_type = "ipv4"
      security_groups = [aws_security_group.SG-ELB.id]
      subnets = ["subnet-09813e2f8d5a42b78",
                  "subnet-0683ab7e3cff043f3",
                  "subnet-082dde53460f5393b",
                  "subnet-00b792b9f33ec13e1",
                  "subnet-032a181e07799834d",
                  "subnet-0ecfa5a12ba10a5da"]
      tags = {
        Name = "ELB-terraform"
      }
}

resource "aws_lb_target_group" "my-target-group" {
      name = "mi-target-gruop-terraform"
      port = 80
      protocol = "HTTP"
      protocol_version = "HTTP1"
      target_type = "instance"
      vpc_id = "vpc-0d525517771575651"
      load_balancing_algorithm_type = "round_robin"
      health_check {
        enabled = true
        protocol = "HTTP"
        port = 80
        path = "/"
        interval = 30
        timeout = 5 
        healthy_threshold = 2 
        unhealthy_threshold = 2
        matcher = "200"      
      }
      tags = {
        Name = "mi-target-gruops-terraform"
      }
}
resource "aws_lb_target_group_attachment" "mi-target-group-instancias-attachment" {
      count            = 3
      target_group_arn = aws_lb_target_group.my-target-group.arn
      target_id        = aws_instance.mi_instancia_2[count.index].id
      port             = 80
}

// crear el listener del ALB
resource "aws_lb_listener" "mi-listner-http" {
      load_balancer_arn = aws_lb.mi-alb-terraform.arn
      port              = 80
      protocol          = "HTTP"
      default_action {
            type             = "forward"
            target_group_arn = aws_lb_target_group.my-target-group.arn
      }
}

