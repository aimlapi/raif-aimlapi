# frozen_string_literal: true

# AI/ML API (https://aimlapi.com) serves models from many vendors behind one
# OpenAI-compatible Chat Completions endpoint. The base URL is fixed so the API
# key is only ever sent to api.aimlapi.com.
class Raif::Llms::Aimlapi < Raif::Llm
  include Raif::Concerns::Llms::OpenAiCompletions::Protocol

  BASE_URL = "https://api.aimlapi.com/v1"

  def perform_model_completion!(model_completion, &block)
    parameters = build_request_parameters(model_completion)
    response = connection.post("chat/completions") do |req|
      req.body = parameters
      req.options.on_data = streaming_chunk_handler(model_completion, &block) if model_completion.stream_response?
    end

    unless model_completion.stream_response?
      update_model_completion(model_completion, response.body)
    end

    model_completion
  end

private

  def connection
    @connection ||= Faraday.new(url: BASE_URL, request: Raif.default_request_options) do |f|
      f.headers["Authorization"] = "Bearer #{Raif.config.aimlapi_api_key}"
      f.request :json
      f.response :json
      f.response :raise_error
    end
  end

  def build_request_parameters(model_completion)
    params = {
      model: model_completion.model_api_name,
      messages: chat_completions_messages(model_completion)
    }
    params[:temperature] = (model_completion.temperature || default_temperature).to_f if supports_temperature?

    max_tokens = model_completion.max_completion_tokens || default_max_completion_tokens
    params[:max_tokens] = max_tokens if max_tokens.present?

    apply_chat_completions_tool_parameters!(params, model_completion)
    apply_chat_completions_streaming_parameters!(params, model_completion)
    apply_chat_completions_response_format!(params, model_completion)
  end
end
