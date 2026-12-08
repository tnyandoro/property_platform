require "vips"

# Keep libvips from multiplying CPU and memory use across concurrent uploads.
# The application-level upload limiter bounds simultaneous image/PDF work;
# these limits bound libvips' own operation cache within each web process.
Vips.concurrency_set(ENV.fetch("VIPS_CONCURRENCY", "1").to_i)
Vips.cache_set_max_mem(64 * 1024 * 1024)
Vips.cache_set_max(100)
Vips.cache_set_max_files(20)
