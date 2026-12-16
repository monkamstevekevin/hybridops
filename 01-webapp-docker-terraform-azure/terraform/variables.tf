variable "prefix" {
  type        = string
  default     = "hybridops01"
  description = "Prefix used to name all resources of this project (e.g. rg-hybridops01)"
}

variable "location" {
  type        = string
  default     = "canadacentral"
  description = "Azure region where the resources are deployed"
}
