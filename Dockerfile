FROM ruby:4.1 AS development
WORKDIR /app
COPY Gemfile Gemfile.lock ./
RUN bundle install
COPY . .
CMD ["bundle", "exec", "rake"]

FROM ruby:4.1 AS build
WORKDIR /app
ENV BUNDLE_WITHOUT=development:test
COPY Gemfile Gemfile.lock ./
RUN bundle install

FROM ruby:4.1-slim AS runtime
WORKDIR /app
ENV APP_ENV=production \
    BUNDLE_WITHOUT=development:test \
    DATABASE_URL=sqlite:///app/data/app.sqlite3
COPY --from=build /usr/local/bundle /usr/local/bundle
COPY . .
RUN useradd --system app && mkdir data && chown app data
USER app
EXPOSE 9292
CMD ["sh", "-c", "bundle exec sequel -m db/migrations $DATABASE_URL && exec bundle exec puma -C config/puma.rb"]
