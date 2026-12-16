# frozen_string_literal: true

# AI/ML API's OpenAI-compatible Chat Completions endpoint (Raif::Llms::Aimlapi).
# Rates and capabilities are the openai/chat-completions rows of
# https://api.aimlapi.com/v1/models?include=all, checked 2026-12-16.
provider :aimlapi do |p|
  p.references(
    models_doc: "https://docs.aimlapi.com/api-references/model-database",
    pricing: "https://aimlapi.com/ai-ml-api-pricing",
    deprecations: "https://docs.aimlapi.com/api-references/model-database"
  )

  p.model(
    key: :aimlapi_gpt_5_4_mini,
    api_name: "openai/gpt-5.4-mini",
    display_name: "GPT-5.4 Mini (via AI/ML API)",
    pricing: {
      cache_read_per_million: 0.1587,
      input_per_million: 1.587,
      output_per_million: 9.522
    },
    capabilities: {
      temperature: false,
      structured_outputs: true,
      native_tool_use: true,
      streaming: true,
      batch_inference: false,
      images: true,
      pdfs: false,
      provider_managed_tools: []
    },
    lifecycle: {
      status: :active,
      added_on: Date.new(2026, 12, 16)
    }
  )

  p.model(
    key: :aimlapi_claude_sonnet_5_5,
    api_name: "anthropic/claude-sonnet-5-5",
    display_name: "Claude Sonnet 5.5 (via AI/ML API)",
    pricing: {
      cache_read_per_million: 0.1,
      input_per_million: 2.0,
      output_per_million: 10.0
    },
    capabilities: {
      temperature: false,
      # The catalog does not list structured_output for this model on Chat Completions,
      # so JSON requests use json_object mode.
      structured_outputs: false,
      native_tool_use: true,
      streaming: true,
      batch_inference: false,
      images: true,
      pdfs: false,
      provider_managed_tools: []
    },
    lifecycle: {
      status: :active,
      added_on: Date.new(2026, 12, 16)
    }
  )

  p.model(
    key: :aimlapi_gemini_3_8_flash,
    api_name: "google/gemini-3-8-flash",
    display_name: "Gemini 3.8 Flash (via AI/ML API)",
    max_completion_tokens: 65_536,
    pricing: {
      cache_read_per_million: 0.075,
      input_per_million: 0.75,
      output_per_million: 3.75
    },
    capabilities: {
      temperature: false,
      structured_outputs: true,
      native_tool_use: true,
      streaming: true,
      batch_inference: false,
      images: true,
      pdfs: false,
      provider_managed_tools: []
    },
    lifecycle: {
      status: :active,
      added_on: Date.new(2026, 12, 16)
    }
  )

  p.model(
    key: :aimlapi_deepseek_chat,
    api_name: "deepseek/deepseek-chat",
    display_name: "DeepSeek Chat (via AI/ML API)",
    pricing: {
      cache_read_per_million: 0.003,
      input_per_million: 0.15,
      output_per_million: 0.6,
      note: "The floating deepseek-chat id; AI/ML API currently serves DeepSeek V4.1 Flash behind it."
    },
    capabilities: {
      temperature: true,
      structured_outputs: true,
      native_tool_use: true,
      streaming: true,
      batch_inference: false,
      images: false,
      pdfs: false,
      provider_managed_tools: []
    },
    lifecycle: {
      status: :active,
      added_on: Date.new(2026, 12, 16)
    }
  )
end
