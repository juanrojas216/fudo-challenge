FROM ruby:4.1
RUN apt-get update && apt-get install -y --no-install-recommends wrk
WORKDIR /benchmark
COPY Gemfile Gemfile.lock ./
RUN bundle install
COPY . .
CMD ["ruby", "run.rb"]
