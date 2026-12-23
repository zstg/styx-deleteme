inputs.nixcache.url = "github:cmspam/nixcache-oci";

services.nixcache-proxy = {
  enable = true;
  repo = "zstg/styx";
  publicKey = "your-cache-1:BASE64...=";  # or requireSignatures = false for personal use
};   
