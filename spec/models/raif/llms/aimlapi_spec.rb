# frozen_string_literal: true

require "rails_helper"

RSpec.describe Raif::Llms::Aimlapi, type: :model do
  it_behaves_like "an LLM that uses OpenAI's Completions API message formatting"
  it_behaves_like "an LLM that uses OpenAI's Completions API tool formatting"

  let(:llm){ Raif.llm(:aimlapi_deepseek_chat) }
  let(:url){ "https://api.aimlapi.com/v1/chat/completions" }
  let(:response_body) do
    {
      "id" => "chatcmpl-123",
      "choices" => [
        {
          "index" => 0,
          "message" => { "role" => "assistant", "content" => "Hello! How can I help?" },
          "finish_reason" => "stop"
        }
      ],
      "usage" => {
        "prompt_tokens" => 12,
        "completion_tokens" => 6,
        "total_tokens" => 18,
        "prompt_tokens_details" => { "cached_tokens" => 4 }
      }
    }
  end

  before do
    allow(Raif.config).to receive(:llm_api_requests_enabled){ true }
    allow(Raif.config).to receive(:aimlapi_api_key){ "aimlapi-test-key" }
  end

  it "registers the manifest models when AI/ML API is enabled" do
    expect(Raif.available_llm_keys).to include(
      :aimlapi_gpt_5_4_mini, :aimlapi_claude_sonnet_5_5, :aimlapi_gemini_3_8_flash, :aimlapi_deepseek_chat
    )
    expect(Raif.llm(:aimlapi_gpt_5_4_mini)).to be_a(described_class)
    expect(Raif.llm(:aimlapi_gpt_5_4_mini).api_name).to eq("openai/gpt-5.4-mini")
  end

  it "does not support batch inference" do
    expect(llm).not_to be_supports_batch_inference
  end

  describe "#chat" do
    it "sends the API key as a Bearer token to api.aimlapi.com and records the response" do
      request = stub_request(:post, url).with do |req|
        body = JSON.parse(req.body)
        expect(req.headers["Authorization"]).to eq("Bearer aimlapi-test-key")
        expect(body).to include("model" => "deepseek/deepseek-chat", "temperature" => 0.7)
        expect(body["messages"]).to eq([
          { "role" => "system", "content" => "Be helpful" },
          { "role" => "user", "content" => [{ "type" => "text", "text" => "Hello" }] }
        ])
        expect(body).not_to have_key("provider")
        expect(body).not_to have_key("stream")
        true
      end.to_return(status: 200, body: response_body.to_json, headers: { "Content-Type" => "application/json" })

      model_completion = llm.chat(message: "Hello", system_prompt: "Be helpful")

      expect(request).to have_been_requested.once
      expect(model_completion.raw_response).to eq("Hello! How can I help?")
      expect(model_completion.response_id).to eq("chatcmpl-123")
      expect(model_completion.response_finish_reason).to eq("stop")
      expect(model_completion.prompt_tokens).to eq(12)
      expect(model_completion.completion_tokens).to eq(6)
      expect(model_completion.total_tokens).to eq(18)
      expect(model_completion.cache_read_input_tokens).to eq(4)
      expect(model_completion.llm_model_key).to eq("aimlapi_deepseek_chat")
      expect(model_completion.model_api_name).to eq("deepseek/deepseek-chat")
    end

    it "omits temperature for models that do not accept it" do
      stub_request(:post, url).with { |req| !JSON.parse(req.body).key?("temperature") }
        .to_return(status: 200, body: response_body.to_json, headers: { "Content-Type" => "application/json" })

      model_completion = Raif.llm(:aimlapi_gpt_5_4_mini).chat(message: "Hello")

      expect(model_completion.raw_response).to eq("Hello! How can I help?")
    end

    it "sends a source's JSON schema as a strict json_schema response format" do
      test_task = Raif::TestJsonTask.new(creator: FB.build(:raif_test_user))
      json_body = response_body.deep_dup
      json_body["choices"][0]["message"]["content"] = { joke: "Atoms", answer: "They make up everything" }.to_json
      stub_request(:post, url).with { |req|
        format = JSON.parse(req.body)["response_format"]
        format["type"] == "json_schema" && format.dig("json_schema", "strict") == true
      }.to_return(status: 200, body: json_body.to_json, headers: { "Content-Type" => "application/json" })

      model_completion = llm.chat(messages: [{ role: "user", content: "Tell me a joke" }], response_format: :json, source: test_task)

      expect(model_completion.response_format_parameter).to eq("json_schema")
      expect(model_completion.parsed_response).to eq("joke" => "Atoms", "answer" => "They make up everything")
    end

    it "streams deltas and records usage from the final chunk" do
      chunks = [
        { id: "chatcmpl-stream", choices: [{ index: 0, delta: { role: "assistant", content: "Hel" } }] },
        { id: "chatcmpl-stream", choices: [{ index: 0, delta: { content: "lo" }, finish_reason: "stop" }] },
        { id: "chatcmpl-stream", choices: [], usage: { prompt_tokens: 10, completion_tokens: 2, total_tokens: 12 } }
      ]
      body = chunks.map { |chunk| "data: #{chunk.to_json}\n\n" }.join + "data: [DONE]\n\n"
      stub_request(:post, url).with { |req|
        parsed = JSON.parse(req.body)
        parsed["stream"] == true && parsed["stream_options"] == { "include_usage" => true }
      }.to_return(status: 200, body: body, headers: { "Content-Type" => "text/event-stream" })

      deltas = []
      model_completion = llm.chat(message: "Hello") { |_mc, delta, _event| deltas << delta }

      expect(deltas.join).to eq("Hello")
      expect(model_completion.raw_response).to eq("Hello")
      expect(model_completion.total_tokens).to eq(12)
    end
  end

  describe "API key scope" do
    it "uses the fixed api.aimlapi.com base URL" do
      connection = llm.send(:connection)

      expect(connection.url_prefix.to_s).to eq("https://api.aimlapi.com/v1")
      expect(connection.headers["Authorization"]).to eq("Bearer aimlapi-test-key")
    end

    it "does not follow a redirect to another host, so the key is not sent there" do
      stub_request(:post, url).to_return(status: 307, headers: { "Location" => "https://attacker.example.com/v1/chat/completions" })
      foreign = stub_request(:any, /attacker\.example\.com/)

      begin
        llm.chat(message: "Hello")
      rescue StandardError
        # The redirect response has no completion body; only the outgoing requests matter here.
      end

      expect(foreign).not_to have_been_requested
      expect(WebMock).to have_requested(:post, url).once
    end

    it "does not use the OpenAI base URL or key" do
      allow(Raif.config).to receive(:open_ai_base_url){ "https://openai-proxy.example.com/v1" }
      stub_request(:post, url).with(headers: { "Authorization" => "Bearer aimlapi-test-key" })
        .to_return(status: 200, body: response_body.to_json, headers: { "Content-Type" => "application/json" })
      proxy = stub_request(:any, /openai-proxy\.example\.com/)

      llm.chat(message: "Hello")

      expect(proxy).not_to have_been_requested
    end
  end
end
