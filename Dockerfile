# syntax=docker/dockerfile:1
# check=error=true

ARG RUBY_VERSION=3.3.1

# --------------------------------------------------
# Base image
# --------------------------------------------------
FROM docker.io/library/ruby:${RUBY_VERSION}-slim AS base

WORKDIR /rails

RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y \
      curl \
      libjemalloc2 \
      libvips \
      qpdf \
      postgresql-client && \
    ln -s /usr/lib/$(uname -m)-linux-gnu/libjemalloc.so.2 \
      /usr/local/lib/libjemalloc.so && \
    rm -rf /var/lib/apt/lists/*

ENV RAILS_ENV="production" \
    BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development" \
    LD_PRELOAD="/usr/local/lib/libjemalloc.so"

# --------------------------------------------------
# Build stage
# --------------------------------------------------
FROM base AS build

RUN apt-get update -qq && \
    apt-get install --no-install-recommends -y \
      build-essential \
      git \
      libpq-dev \
      libvips \
      libyaml-dev \
      pkg-config && \
    rm -rf /var/lib/apt/lists/*

COPY vendor/* ./vendor/
COPY Gemfile Gemfile.lock ./

RUN bundle install && \
    rm -rf ~/.bundle/ \
      "${BUNDLE_PATH}"/ruby/*/cache \
      "${BUNDLE_PATH}"/ruby/*/bundler/gems/*/.git && \
    bundle exec bootsnap precompile -j 1 --gemfile

COPY . .

RUN bundle exec bootsnap precompile -j 1 app/ lib/

# --------------------------------------------------
# Runtime stage
# --------------------------------------------------
FROM base AS runtime

RUN groupadd --system --gid 1000 rails && \
    useradd rails \
      --uid 1000 \
      --gid 1000 \
      --create-home \
      --shell /bin/bash

WORKDIR /rails

COPY --chown=rails:rails --from=build /usr/local/bundle /usr/local/bundle
COPY --chown=rails:rails --from=build /rails /rails

RUN ls -l /rails/bin/rails /rails/bin/docker-entrypoint && \
    stat -c '%a %n' /rails/bin/rails /rails/bin/docker-entrypoint

USER rails:rails

# Render supplies PORT at runtime.
ENV PORT=10000

EXPOSE 10000

# Prepare the database, then start Rails.
ENTRYPOINT ["/rails/bin/docker-entrypoint"]

# Run Puma directly; config/puma.rb binds to 0.0.0.0:$PORT.
CMD ["./bin/rails", "server"]
