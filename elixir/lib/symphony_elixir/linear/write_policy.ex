defmodule SymphonyElixir.Linear.WritePolicy do
  @moduledoc false

  @japanese_script_pattern ~r/[\p{Han}\p{Hiragana}\p{Katakana}]/u
  @inline_block_string_pattern ~r/\b(body|bodyData|body_data|comment|description|descriptionData|description_data|summary|title)\s*:\s*"""(.*?)"""/su
  @inline_string_pattern ~r/\b(body|bodyData|body_data|comment|description|descriptionData|description_data|summary|title)\s*:\s*"((?:\\.|[^"\\])*)"/u
  @user_visible_text_keys MapSet.new([
                            "body",
                            "bodyData",
                            "body_data",
                            "comment",
                            "description",
                            "descriptionData",
                            "description_data",
                            "summary",
                            "title"
                          ])

  @type violation :: %{
          path: String.t(),
          reason: :missing_japanese_text
        }

  @spec validate_user_visible_text(String.t(), String.t()) :: :ok | {:error, {:linear_write_policy, [violation()]}}
  def validate_user_visible_text(text, path \\ "$") when is_binary(text) and is_binary(path) do
    if japanese_text?(text) do
      :ok
    else
      {:error, {:linear_write_policy, [%{path: path, reason: :missing_japanese_text}]}}
    end
  end

  @spec validate_graphql_mutation(String.t(), map()) :: :ok | {:error, {:linear_write_policy, [violation()]}}
  def validate_graphql_mutation(query, variables) when is_binary(query) and is_map(variables) do
    if mutation?(query) do
      (collect_inline_text_violations(query) ++
         collect_user_visible_text_violations(variables, "$variables"))
      |> case do
        [] -> :ok
        violations -> {:error, {:linear_write_policy, violations}}
      end
    else
      :ok
    end
  end

  defp mutation?(query) do
    query
    |> String.trim_leading()
    |> String.match?(~r/^mutation\b/i)
  end

  defp collect_user_visible_text_violations(value, path)

  defp collect_user_visible_text_violations(value, path) when is_map(value) do
    Enum.flat_map(value, fn {key, nested} ->
      key_string = to_string(key)
      nested_path = path <> "." <> key_string

      cond do
        user_visible_text_key?(key_string) and is_binary(nested) ->
          text_violation(nested, nested_path)

        is_map(nested) or is_list(nested) ->
          collect_user_visible_text_violations(nested, nested_path)

        true ->
          []
      end
    end)
  end

  defp collect_user_visible_text_violations(values, path) when is_list(values) do
    values
    |> Enum.with_index()
    |> Enum.flat_map(fn {value, index} ->
      collect_user_visible_text_violations(value, "#{path}[#{index}]")
    end)
  end

  defp collect_user_visible_text_violations(_value, _path), do: []

  defp collect_inline_text_violations(query) do
    inline_string_violations(query, @inline_block_string_pattern) ++
      inline_string_violations(query, @inline_string_pattern)
  end

  defp inline_string_violations(query, pattern) do
    pattern
    |> Regex.scan(query, capture: :all_but_first)
    |> Enum.flat_map(fn [field, text] ->
      text_violation(text, "$query.#{field}")
    end)
  end

  defp user_visible_text_key?(key) do
    MapSet.member?(@user_visible_text_keys, key)
  end

  defp text_violation(text, path) do
    case validate_user_visible_text(text, path) do
      :ok -> []
      {:error, {:linear_write_policy, violations}} -> violations
    end
  end

  defp japanese_text?(text) when is_binary(text) do
    String.match?(text, @japanese_script_pattern)
  end
end
