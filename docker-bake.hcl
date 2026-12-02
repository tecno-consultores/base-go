variable "IMAGE_NAME" {
  default = "sinfallas/base-go"
}

variable "GO_VERSIONS" {
  default = "1.26,1.27"
}

variable "LATEST_VERSION" {
  default = "1.27"
}

variable "BUILD_DATE" {
  default = ""
}

variable "HOST_PLATFORM" {
  default = "linux/amd64"
}

variable "PLATFORMS" {
  default = "linux/arm64,linux/amd64"
}

group "default" {
  targets = ["validate"]
}

target "_common" {
  context    = "."
  dockerfile = "Dockerfile"
  pull       = true
  args = {
    BUILD_DATE = BUILD_DATE != "" ? BUILD_DATE : timestamp()
  }
}

target "validate" {
  inherits = ["_common"]
  name     = "validate-${replace(ver, ".", "-")}"
  matrix = {
    ver = split(",", GO_VERSIONS)
  }
  args = {
    GO_VERSION = ver
  }
  platforms = [HOST_PLATFORM]
  tags      = ["${IMAGE_NAME}:validate-${ver}"]
  output    = ["type=docker,compression=uncompressed"]
}

target "validate-arm64" {
  inherits  = ["_common"]
  platforms = ["linux/arm64"]
  args = {
    GO_VERSION = LATEST_VERSION
  }
  tags   = ["${IMAGE_NAME}:validate-arm64-${LATEST_VERSION}"]
  output = ["type=docker,compression=uncompressed"]
}

target "release" {
  inherits = ["_common"]
  name     = "go-${replace(ver, ".", "-")}"
  matrix = {
    ver = split(",", GO_VERSIONS)
  }
  args = {
    GO_VERSION = ver
  }
  platforms = split(",", PLATFORMS)
  tags = ver == LATEST_VERSION ? [
    "${IMAGE_NAME}:${ver}",
    "${IMAGE_NAME}:latest",
  ] : [
    "${IMAGE_NAME}:${ver}",
  ]
}
