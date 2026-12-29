# frozen_string_literal: true

port ENV.fetch("PORT", 9292)
threads 5, 5
workers 0
