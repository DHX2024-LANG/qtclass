variable "region" {
  description = "阿里云地域"
  type        = string
  default     = "cn-hangzhou"
}

variable "project" {
  description = "项目名（资源命名前缀）"
  type        = string
  default     = "qtclass"
}

variable "environment" {
  description = "环境：dev / prod"
  type        = string
  default     = "prod"
}

variable "image" {
  description = "FC 容器镜像（ACR 地址）。由 CI 注入"
  type        = string
}

variable "api_base_url" {
  description = "上游 API 网关基址（QTCLASS_API_BASE_URL）：课程云与学习云分别派生 /qtcloud-course、/qtcloud-learn"
  type        = string
  default     = "https://api.quanttide.com"
}

variable "qtpay_api_base_url" {
  description = "支付云基址（QTPAY_API_BASE_URL）；留空则支付代理不可用，既有接口不受影响"
  type        = string
  default     = ""
}

variable "qtpay_service_token" {
  description = "支付云服务凭据（QTPAY_SERVICE_TOKEN），与 qtcloud-pay 的 SERVICE_TOKEN 同值；留空则支付代理不可用"
  type        = string
  sensitive   = true
  default     = ""
}

variable "fc_memory" {
  description = "FC 函数内存（MB）"
  type        = number
  default     = 512
}

variable "fc_timeout" {
  description = "FC 函数超时（秒）"
  type        = number
  default     = 60
}
