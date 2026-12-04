frontend_origin = ENV["FRONTEND_URL"].presence || "https://property-platform.vercel.app"
frontend_origin = frontend_origin.delete_suffix("/")

Rails.application.config.middleware.insert_before 0, Rack::Cors do
  allow do
    origins(
      "https://property-platform.vercel.app",
      frontend_origin,
      %r{\Ahttps://property-platform-[a-z0-9-]+-tnyandoro-5563s-projects\.vercel\.app\z}
    )

    resource "*",
      headers: %w[Authorization Content-Type Accept Origin],
      methods: %i[get post put patch delete options head],
      max_age: 600
  end
end
