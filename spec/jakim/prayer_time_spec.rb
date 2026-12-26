# frozen_string_literal: true

require "spec_helper"

RSpec.describe Jakim::PrayerTime do
  let(:body) { { "status" => "OK!", "prayerTime" => [] }.to_json }
  let(:headers) { { "Content-Type" => "application/json" } }

  def stub_esolat
    stub_request(:get, %r{\Ahttps://www\.e-solat\.gov\.my/index\.php}).to_return(status: 200, body: body, headers: headers)
  end

  describe "endpoints" do
    before { travel_to Time.utc(2025, 6, 1) }

    it "requests daily prayer times with today period" do
      stub = stub_esolat
      described_class.daily(zone: "WLY01")

      expect(stub).to have_been_requested
      expect(WebMock).to have_requested(:get, "https://www.e-solat.gov.my/index.php")
        .with(query: hash_including("r" => "esolatApi/TakwimSolat", "period" => "today", "zone" => "WLY01"))
    end

    it "requests monthly prayer times with month period" do
      stub_esolat
      described_class.monthly(zone: "SGR01", month: 2, year: 2025)

      expect(WebMock).to have_requested(:get, "https://www.e-solat.gov.my/index.php")
        .with(query: hash_including("period" => "month", "month" => "2", "year" => "2025"))
    end

    it "requests yearly prayer times with year period" do
      stub_esolat
      described_class.yearly(zone: "SGR01", year: 2025)

      expect(WebMock).to have_requested(:get, "https://www.e-solat.gov.my/index.php")
        .with(query: hash_including("period" => "year", "year" => "2025"))
    end

    it "requests islamic events" do
      stub_esolat
      described_class.islamic_events

      expect(WebMock).to have_requested(:get, "https://www.e-solat.gov.my/index.php")
        .with(query: hash_including("r" => "esolatApi/islamicevent", "type" => "all"))
    end

    it "upcases the zone param" do
      stub_esolat
      described_class.daily(zone: "wly01")

      expect(WebMock).to have_requested(:get, "https://www.e-solat.gov.my/index.php")
        .with(query: hash_including("zone" => "WLY01"))
    end

    it "sends a browser User-Agent (e-Solat blocks default clients)" do
      stub_esolat
      described_class.daily

      expect(WebMock).to have_requested(:get, "https://www.e-solat.gov.my/index.php")
        .with(headers: { "User-Agent" => /Mozilla/ }, query: hash_including("period" => "today"))
    end

    it "parses the JSON body into the result" do
      stub_esolat
      result = described_class.daily(zone: "SGR01")

      expect(result.status).to eq("OK!")
    end
  end

  # e-Solat's month and year periods answer with the current year whatever year
  # is asked for. Its duration period is the only one that honours the year.
  describe "another year" do
    before do
      travel_to Time.utc(2026, 12, 26)
      stub_request(:any, %r{\Ahttps://www\.e-solat\.gov\.my/index\.php}).to_return(status: 200, body: body, headers: headers)
    end

    def have_posted(from, to, zone: "JHR01")
      have_requested(:post, "https://www.e-solat.gov.my/index.php")
        .with(query: { "r" => "esolatApi/TakwimSolat", "period" => "duration", "zone" => zone },
              body: { "datestart" => from, "dateend" => to },
              headers: { "User-Agent" => /Mozilla/ })
    end

    it "posts the span of a duration" do
      described_class.duration(zone: "jhr01", datestart: Date.new(2027, 1, 5), dateend: "2027-01-09")

      expect(WebMock).to have_posted("2027-01-05", "2027-01-09")
    end

    it "asks next year by duration" do
      described_class.yearly(zone: "jhr01", year: 2027)

      expect(WebMock).to have_posted("2027-01-01", "2027-12-31")
      expect(WebMock).not_to have_requested(:get, /e-solat/)
    end

    it "asks a previous year by duration, with the year as a string" do
      described_class.yearly(zone: "JHR01", year: "2025")

      expect(WebMock).to have_posted("2025-01-01", "2025-12-31")
    end

    it "asks a month of another year by duration, leap day included" do
      described_class.monthly(zone: "JHR01", month: "2", year: 2024)

      expect(WebMock).to have_posted("2024-02-01", "2024-02-29")
    end

    it "keeps the default zone" do
      described_class.yearly(year: 2027)

      expect(WebMock).to have_posted("2027-01-01", "2027-12-31", zone: "SGR01")
    end

    it "asks this year by the year and month periods" do
      described_class.yearly(zone: "JHR01", year: 2026)
      described_class.monthly(zone: "JHR01", month: 2, year: 2026)

      expect(WebMock).to have_requested(:get, /period=year/).once
      expect(WebMock).to have_requested(:get, /period=month/).once
      expect(WebMock).not_to have_requested(:post, /e-solat/)
    end

    it "asks this year's month by number, whatever the current month" do
      described_class.monthly(zone: "JHR01", month: 2)

      expect(WebMock).to have_requested(:get, "https://www.e-solat.gov.my/index.php")
        .with(query: hash_including("period" => "month", "month" => "2", "year" => "2026"))
    end

    it "takes the current year and month from Malaysian time, at the time of the call" do
      travel_to Time.utc(2026, 12, 31, 16, 30) # 00:30 on 1 January 2027 in Malaysia
      described_class.monthly(zone: "JHR01")
      described_class.yearly(zone: "JHR01", year: 2027)

      expect(WebMock).to have_requested(:get, "https://www.e-solat.gov.my/index.php")
        .with(query: hash_including("period" => "month", "month" => "1", "year" => "2027"))
      expect(WebMock).to have_requested(:get, "https://www.e-solat.gov.my/index.php")
        .with(query: hash_including("period" => "year", "year" => "2027"))
    end
  end

  describe ".weekly" do
    before { travel_to Time.utc(2026, 12, 26) }

    def stub_span(from, to, prayer_time, status: "OK!")
      stub_request(:post, /period=duration&r=esolatApi.*&zone=JHR01/)
        .with(body: { "datestart" => from, "dateend" => to })
        .to_return(status: 200, headers: headers, body: { "prayerTime" => prayer_time, "status" => status }.to_json)
    end

    def dates(result) = result.as_json["prayerTime"].map { |day| day["date"] }

    it "asks an ISO week of any year, Monday to Sunday" do
      stub_span("2027-02-01", "2027-02-07", [ { "date" => "01-Feb-2027" } ])

      expect(dates(described_class.weekly(zone: "jhr01", week: 5, year: "2027"))).to eq([ "01-Feb-2027" ])
    end

    it "asks this week by default" do
      stub = stub_span("2026-12-21", "2026-12-27", [ { "date" => "21-Dis-2026" } ])
      described_class.weekly(zone: "JHR01")

      expect(stub).to have_been_requested.once
    end

    it "joins the two halves of a week over a new year" do
      stub_span("2026-12-28", "2026-12-31", [ { "date" => "30-Dis-2026" }, { "date" => "31-Dis-2026" } ])
      stub_span("2027-01-01", "2027-01-03", [ { "date" => "01-Jan-2027" } ])

      expect(dates(described_class.weekly(zone: "JHR01", week: 53, year: 2026)))
        .to eq([ "30-Dis-2026", "31-Dis-2026", "01-Jan-2027" ])
    end

    it "answers with the published half when the other has no rows" do
      none = { "data" => [ "No data available for the current request" ] }
      stub_span("2026-12-28", "2026-12-31", [ { "date" => "31-Dis-2026" } ])
      stub_span("2027-01-01", "2027-01-03", none, status: "NO_RECORD!")

      expect(dates(described_class.weekly(zone: "JHR01", week: 53, year: 2026))).to eq([ "31-Dis-2026" ])
    end

    it "keeps e-Solat's NO_RECORD! when the week has no rows" do
      stub_span("2028-01-31", "2028-02-06", { "data" => [ "none" ] }, status: "NO_RECORD!")

      expect(described_class.weekly(zone: "JHR01", week: 5, year: 2028).status).to eq("NO_RECORD!")
    end

    it "raises for a week the year does not have" do
      expect { described_class.weekly(zone: "JHR01", week: 53, year: 2027) }.to raise_error(Date::Error)
    end
  end

  # `set_cache_header` is exercised directly because it's a private
  # after_request callback that computes the `Expires` header from the
  # completed request's query string (Faraday response env).
  describe "#set_cache_header" do
    subject(:resource) { described_class.new }

    def fake_response(query, rows: [ { "date" => "01-Feb-2025" } ], body: { "prayerTime" => rows })
      url = URI.parse("https://www.e-solat.gov.my/index.php?#{query}")
      instance_double(Faraday::Env, url: url, response_headers: {}, body: body.to_json)
    end

    it "computes the monthly expiry from the request's own year param, not the current year" do
      response = fake_response("period=month&zone=SGR01&month=2&year=2025")

      resource.send(:set_cache_header, :monthly, response)

      expect(response.response_headers["Expires"]).to eq("2025-02-28T23:59:59+08:00")
    end

    it "falls back to the current year for monthly when no year param is present" do
      travel_to Time.utc(2025, 12, 31, 17, 0)
      response = fake_response("period=month&zone=SGR01&month=2",
                               rows: [ { "date" => "01-Feb-2026" } ])

      resource.send(:set_cache_header, :monthly, response)

      expect(response.response_headers["Expires"]).to eq("2026-02-28T23:59:59+08:00")
    end

    it "expires a daily answer at the end of the day in Malaysia" do
      travel_to Time.utc(2026, 12, 26, 15, 30) # 23:30 in Malaysia
      response = fake_response("period=today&zone=SGR01", rows: [ { "date" => "26-Dis-2026" } ])

      resource.send(:set_cache_header, :daily, response)

      expect(response.response_headers["Expires"]).to eq("2026-12-26T23:59:59+08:00")
    end

    it "sets no daily expiry when e-Solat answers with another day" do
      travel_to Time.utc(2026, 12, 26, 15, 30) # 23:30 in Malaysia
      response = fake_response("period=today&zone=SGR01", rows: [ { "date" => "25-Dis-2026" } ])

      resource.send(:set_cache_header, :daily, response)

      expect(response.response_headers).not_to have_key("Expires")
    end

    it "sets no daily expiry for an answer with no rows" do
      travel_to Time.utc(2026, 12, 26, 15, 30) # 23:30 in Malaysia
      response = fake_response("period=today&zone=SGR01", rows: { "data" => [ "none" ] })

      resource.send(:set_cache_header, :daily, response)

      expect(response.response_headers).not_to have_key("Expires")
    end

    it "sets the yearly expiry to the end of the requested year" do
      response = fake_response("period=year&zone=SGR01&year=2027", rows: [ { "date" => "01-Jan-2027" } ])

      resource.send(:set_cache_header, :yearly, response)

      expect(response.response_headers["Expires"]).to eq("2027-12-31T23:59:59+08:00")
    end

    it "sets no monthly expiry when e-Solat answers with another year" do
      response = fake_response("period=month&zone=SGR01&month=1&year=2027", rows: [ { "date" => "01-Jan-2026" } ])

      resource.send(:set_cache_header, :monthly, response)

      expect(response.response_headers).not_to have_key("Expires")
    end

    it "sets no yearly expiry when e-Solat answers with another year" do
      response = fake_response("period=year&zone=SGR01&year=2027", rows: [ { "date" => "01-Jan-2026" } ])

      resource.send(:set_cache_header, :yearly, response)

      expect(response.response_headers).not_to have_key("Expires")
    end

    it "sets no monthly expiry for an empty answer" do
      response = fake_response("period=month&zone=SGR01&month=2&year=2025", rows: [])

      resource.send(:set_cache_header, :monthly, response)

      expect(response.response_headers).not_to have_key("Expires")
    end

    it "sets no monthly expiry when the body is not JSON" do
      url = URI.parse("https://www.e-solat.gov.my/index.php?period=month&zone=SGR01&month=2&year=2025")
      response = instance_double(Faraday::Env, url: url, response_headers: {}, body: "not json")

      resource.send(:set_cache_header, :monthly, response)

      expect(response.response_headers).not_to have_key("Expires")
    end

    it "sets the islamic events expiry to the end of the current year" do
      travel_to Time.utc(2026, 12, 26)
      response = fake_response("type=all", body: { "event" => [ { "tarikh_miladi" => "27-Jun-2026" } ] })

      resource.send(:set_cache_header, :islamic_events, response)

      expect(response.response_headers["Expires"]).to eq("2026-12-31T23:59:59+08:00")
    end

    it "sets no islamic events expiry for an empty answer" do
      travel_to Time.utc(2026, 12, 26)
      response = fake_response("type=all", body: { "event" => [] })

      resource.send(:set_cache_header, :islamic_events, response)

      expect(response.response_headers).not_to have_key("Expires")
    end
  end

  it "exposes the Expires header on a live (stubbed) request" do
    stub_request(:get, %r{\Ahttps://www\.e-solat\.gov\.my/index\.php})
      .to_return(status: 200, headers: headers,
                 body: { "status" => "OK!", "prayerTime" => [ { "date" => "01-Feb-2025" } ] }.to_json)
    travel_to Time.utc(2025, 2, 10)
    result = described_class.monthly(zone: "SGR01", month: 2, year: 2025)

    expect(result._headers["Expires"]).to eq("2025-02-28T23:59:59+08:00")
  end

  describe "Flexirest caching" do
    # Flexirest 1.13.2 ignores `cache_store = nil` (its `and return` fires
    # before the assignment), so the store is cleared with _reset_caching!.
    around do |ex|
      Flexirest::Base.cache_store = ActiveSupport::Cache::MemoryStore.new
      Flexirest::Base.perform_caching = true
      ex.run
    ensure
      Flexirest::Base._reset_caching!
    end

    def stub_rows(date)
      stub_request(:get, %r{\Ahttps://www\.e-solat\.gov\.my/index\.php})
        .to_return(status: 200, headers: { "Content-Type" => "application/json" },
                   body: { "status" => "OK!", "prayerTime" => [ { "date" => date } ] }.to_json)
    end

    # The month asked for is the current one: a past month's Expires date is
    # already gone, and Flexirest rightly does not store such an answer.
    it "serves a right-year answer from the cache" do
      stub = stub_rows(described_class.today.strftime("%d-%b-%Y"))
      2.times { described_class.monthly(zone: "SGR01", month: described_class.today.month, year: described_class.today.year) }

      expect(stub).to have_been_requested.once
    end

    it "asks again after a wrong-year answer" do
      stub = stub_rows("01-Jan-#{described_class.today.year - 1}")
      2.times { described_class.monthly(zone: "SGR01", month: 1, year: described_class.today.year) }

      expect(stub).to have_been_requested.twice
    end

    it "asks again for another year, which can be published at any time" do
      stub = stub_request(:post, /period=duration/)
        .to_return(status: 200, body: { "prayerTime" => [] }.to_json, headers: { "Content-Type" => "application/json" })
      2.times { described_class.yearly(zone: "SGR01", year: described_class.today.year + 1) }

      expect(stub).to have_been_requested.twice
    end
  end
end
