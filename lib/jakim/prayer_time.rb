# frozen_string_literal: true

require "json"

module Jakim
  class PrayerTime < Flexirest::Base
    # Malaysia has one time zone and no daylight saving.
    MALAYSIA = "+08:00"

    base_url "https://www.e-solat.gov.my/index.php"

    get :daily, "", defaults: { r: "esolatApi/TakwimSolat", period: "today", zone: "SGR01" }
    get :monthly, "", defaults: { r: "esolatApi/TakwimSolat", period: "month", zone: "SGR01", month: Time.current.month }
    get :yearly, "", defaults: { r: "esolatApi/TakwimSolat", period: "year", zone: "SGR01", year: Time.current.year }
    # Any span of days inside one gregorian year, and the only period that
    # honours the year. e-Solat answers 500 to a span over a new year. It
    # reads the zone from the query string and the dates from the form body.
    post :duration, "?r=esolatApi/TakwimSolat&period=duration&zone=:zone", defaults: { zone: "SGR01" }
    # Mapped here so it shares the resource hooks, but exposed publicly via
    # Jakim::Calendar.islamic_events.
    get :islamic_events, "", defaults: { r: "esolatApi/islamicevent", type: "all" }

    # e-Solat's month and year periods ignore the year they are asked for and
    # answer with the current one. Any other year is asked for by duration.
    # Prepended, so `super` is the mapped request.
    module OtherYears
      def monthly(options = {})
        today = Jakim::PrayerTime.today
        year = (options[:year].presence || today.year).to_i
        month = (options[:month].presence || today.month).to_i
        return super(options.merge(year: year, month: month)) if year == today.year

        span(options, Date.new(year, month, 1).all_month)
      end

      def yearly(options = {})
        today = Jakim::PrayerTime.today
        year = (options[:year].presence || today.year).to_i
        return super(options.merge(year: year)) if year == today.year

        span(options, Date.new(year, 1, 1).all_year)
      end

      # The zone is in the mapped URL, which is built before any before_request
      # hook runs, so it is upcased here.
      def duration(options = {})
        zone = options[:zone]
        super(zone ? options.merge(zone: zone.upcase) : options)
      end

      private

      def span(options, days)
        duration(**options.slice(:zone), datestart: days.first.iso8601, dateend: days.last.iso8601)
      end
    end
    singleton_class.prepend OtherYears

    # An ISO week, Monday to Sunday. `year` is the ISO week year, so week 53 of
    # 2026 ends on 3 January 2027. Always asked for by duration: e-Solat's own
    # week period takes no week or year. A week over a new year takes one
    # request per year, joined into one answer. A half with no rows is left
    # out. Raises Date::Error for a week the year does not have.
    def self.weekly(options = {})
      year = (options[:year].presence || today.cwyear).to_i
      week = (options[:week].presence || today.cweek).to_i
      halves = Date.commercial(year, week).all_week(:monday).group_by(&:year).values
      answers = halves.map { |days| span(options, days) }

      # With no rows prayerTime is an object, not a list.
      first, *rest = answers.select { |answer| answer.prayerTime.is_a?(Flexirest::ResultIterator) }
      rest.each { |answer| answer.prayerTime.each { |day| first.prayerTime << day } }
      first || answers.first
    end

    # Today in Malaysia, whose year is the one e-Solat answers with.
    def self.today
      Time.now.getlocal(MALAYSIA).to_date
    end

    before_request :set_user_agent
    before_request :upcase_zone
    after_request :set_cache_header

    private

    def set_user_agent(name, request)
      request.headers["User-Agent"] = "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
    end

    def upcase_zone(name, request)
      return unless request.get_params[:zone]

      request.get_params[:zone] = request.get_params[:zone].upcase
    end

    # `response` here is the Faraday response env passed to the after_request
    # callback (not our Flexirest::Request instance), so the request's query
    # params are recovered from the completed request URL rather than from a
    # shared class-level accessor (which would race across threads).
    def set_cache_header(name, response)
      params = response.url&.query ? URI.decode_www_form(response.url.query).to_h : {}
      now = Time.now.getlocal(MALAYSIA)

      expiry = case name
      when :daily
        now.end_of_day if rows_on?(response, now.to_date)
      when :monthly
        year = (params["year"].presence || now.year).to_i
        Time.new(year, params["month"].to_i, 1, 0, 0, 0, MALAYSIA).end_of_month if rows_in_year?(response, year)
      when :yearly
        year = params["year"].to_i
        Time.new(year, 12, 31, 0, 0, 0, MALAYSIA).end_of_year if rows_in_year?(response, year)
      when :islamic_events
        now.end_of_year if filled_list(response, "event")
      end

      # No Expires of ours leaves e-Solat's own, which is in the past, so
      # Flexirest does not store the answer.
      response.response_headers["Expires"] = expiry.iso8601 if expiry
    end

    # e-Solat's month and year periods answer with e-Solat's current year. Just
    # after a new year that can still be the old one. Kept until the end of the
    # period asked for, that answer would be served all through it. So only an
    # answer whose every row is in the requested year is cached. An empty
    # answer is not cached either: it can be a hiccup.
    def rows_in_year?(response, year)
      rows = filled_list(response, "prayerTime")
      !!rows&.all? { |row| row.is_a?(Hash) && row["date"].to_s.end_with?("-#{year}") }
    end

    # Just after midnight e-Solat can still answer with yesterday's row. Only
    # the day and year are compared: month names are Malay ("26-Dis-2026").
    def rows_on?(response, date)
      rows = filled_list(response, "prayerTime")
      !!rows&.all? { |row| row.is_a?(Hash) && row["date"].to_s.match?(/\A#{date.strftime("%d")}-.+-#{date.year}\z/) }
    end

    # The list under `key` in the body, or nil when it is missing, empty, not a
    # list, or the body is not a JSON object.
    def filled_list(response, key)
      body = JSON.parse(response.body.to_s)
      list = body[key] if body.is_a?(Hash)
      list if list.is_a?(Array) && list.any?
    rescue JSON::ParserError
      nil
    end
  end
end
