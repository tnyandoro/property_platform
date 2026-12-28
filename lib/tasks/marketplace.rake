namespace :marketplace do
  desc "Seed marketplace countries and currencies without creating demo accounts"
  task seed_reference_data: :environment do
    require Rails.root.join("db/seeds/marketplace_reference_data").to_s

    Marketplace::ReferenceDataSeeder.call
    puts "Marketplace reference data is ready."
  end

  desc "Seed marketplace service categories"
  task seed_service_categories: :environment do
    require Rails.root.join("db/seeds/marketplace_service_categories").to_s

    Marketplace::ServiceCategorySeeder.call
    puts "Marketplace service categories are ready."
  end
end
