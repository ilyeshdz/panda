import '../../features/settings/settings_model.dart';
import '../inference/inference_engine.dart';

/// Builds accurate, engine-agnostic tool specifications and clear instructions
/// so local models know *when* and *how* to call tools instead of only
/// describing what the user could do manually.
class ToolRegistry {
  const ToolRegistry._();

  static List<ToolSpec> activeToolSpecs(
    AppSettings settings, {
    bool hasAuthorizedFolders = false,
  }) {
    return [
      if (settings.enableWebSearch)
        const ToolSpec(
          name: 'web_search',
          description:
              'Search the live web using DuckDuckGo (with Wikipedia fallback). ALWAYS call this for ANY factual question, person, personality, proper name, company, place, historical fact, product, version, news, price, weather, or verifiable claim — do NOT rely on memory alone.',
          parameters: [
            ToolParamSpec(
              name: 'query',
              description: 'Concise search query.',
              required: true,
            ),
          ],
        ),
      if (settings.enableWebFetch)
        const ToolSpec(
          name: 'web_browse',
          description:
              'Fetch and read the readable text of a specific http:// or https:// web page URL.',
          parameters: [
            ToolParamSpec(
              name: 'url',
              description: 'Full URL starting with http:// or https://.',
              required: true,
            ),
          ],
        ),
      if (settings.enableCodeExecution)
        const ToolSpec(
          name: 'run_code',
          description:
              'Execute Python, JavaScript, or arithmetic in an isolated temporary sandbox. ALWAYS use this tool when asked to run code, verify logic, or compute exact numeric results.',
          parameters: [
            ToolParamSpec(
              name: 'language',
              description: 'Programming language or math.',
              type: 'enum',
              enumValues: ['python', 'javascript', 'math'],
              required: true,
            ),
            ToolParamSpec(
              name: 'code',
              description: 'Source code or expression to execute (use real newlines).',
              required: true,
            ),
          ],
        ),
      if (settings.enableDataProcessing)
        const ToolSpec(
          name: 'analyze_data',
          description:
              'Parse and compute statistics on CSV or JSON data (row counts, column types, min, max, mean, sum).',
          parameters: [
            ToolParamSpec(
              name: 'data',
              description: 'Raw CSV or JSON text.',
              required: true,
            ),
            ToolParamSpec(
              name: 'label',
              description: 'Friendly name of the dataset.',
            ),
          ],
        ),
      if (settings.enableFileAnalysis && hasAuthorizedFolders) ...[
        const ToolSpec(
          name: 'list_directory',
          description:
              'List files and subfolders inside one of this project\'s authorized local folders.',
          parameters: [
            ToolParamSpec(
              name: 'path',
              description: 'Folder path inside authorized roots (empty for primary root).',
            ),
            ToolParamSpec(
              name: 'recursive',
              description: 'List recursively if true.',
              type: 'boolean',
            ),
          ],
        ),
        const ToolSpec(
          name: 'search_files',
          description:
              'Search filenames and text content inside this project\'s authorized folders. Prefer this over reading every file.',
          parameters: [
            ToolParamSpec(
              name: 'query',
              description: 'Filename fragment or text to find.',
              required: true,
            ),
            ToolParamSpec(
              name: 'folder',
              description: 'Optional subfolder inside authorized roots.',
            ),
          ],
        ),
        const ToolSpec(
          name: 'read_file',
          description:
              'Read a specific text file (optionally a line range) inside this project\'s authorized folders.',
          parameters: [
            ToolParamSpec(
              name: 'path',
              description: 'Absolute path to the file.',
              required: true,
            ),
            ToolParamSpec(
              name: 'start_line',
              description: 'Optional 1-indexed start line.',
              type: 'integer',
            ),
            ToolParamSpec(
              name: 'end_line',
              description: 'Optional 1-indexed end line.',
              type: 'integer',
            ),
          ],
        ),
        const ToolSpec(
          name: 'create_file',
          description:
              'Create a new file inside an authorized project folder (asks user confirmation).',
          parameters: [
            ToolParamSpec(
              name: 'path',
              description: 'Absolute path for the new file.',
              required: true,
            ),
            ToolParamSpec(
              name: 'content',
              description: 'File text content.',
              required: true,
            ),
          ],
        ),
        const ToolSpec(
          name: 'edit_file',
          description:
              'Replace exact text inside an existing file in an authorized project folder (asks user confirmation).',
          parameters: [
            ToolParamSpec(
              name: 'path',
              description: 'Absolute path to the file.',
              required: true,
            ),
            ToolParamSpec(
              name: 'old_text',
              description: 'Exact existing text to replace.',
              required: true,
            ),
            ToolParamSpec(
              name: 'new_text',
              description: 'Replacement text.',
              required: true,
            ),
          ],
        ),
        const ToolSpec(
          name: 'create_directory',
          description:
              'Create a new folder inside an authorized project folder (asks user confirmation).',
          parameters: [
            ToolParamSpec(
              name: 'path',
              description: 'Absolute path of the folder to create.',
              required: true,
            ),
          ],
        ),
      ] else if (settings.enableFileAnalysis)
        const ToolSpec(
          name: 'read_local_file',
          description:
              'Read the contents of a local file or folder path (asks user permission if not explicitly attached).',
          parameters: [
            ToolParamSpec(
              name: 'path',
              description: 'Absolute path to the file or folder.',
              required: true,
            ),
          ],
        ),
      if (settings.memoryEnabled) ...[
        const ToolSpec(
          name: 'memory_search',
          description:
              'Search saved local memories for preferences or context.',
          parameters: [
            ToolParamSpec(
              name: 'query',
              description: 'Keywords to search in memory.',
              required: true,
            ),
          ],
        ),
        const ToolSpec(
          name: 'memory_create',
          description:
              'Save a lasting, non-sensitive user preference or fact locally. Never save passwords, API keys, or secrets.',
          parameters: [
            ToolParamSpec(
              name: 'content',
              description: 'Concise fact to remember.',
              required: true,
            ),
            ToolParamSpec(
              name: 'category',
              description: 'Memory category.',
              type: 'enum',
              enumValues: ['preference', 'profile', 'project', 'fact', 'general'],
            ),
          ],
        ),
        const ToolSpec(
          name: 'memory_update',
          description: 'Update an existing local memory entry by its id.',
          parameters: [
            ToolParamSpec(name: 'id', description: 'Memory ID.', required: true),
            ToolParamSpec(
              name: 'content',
              description: 'Updated memory text.',
              required: true,
            ),
          ],
        ),
        const ToolSpec(
          name: 'memory_delete',
          description: 'Delete a local memory entry by its id.',
          parameters: [
            ToolParamSpec(name: 'id', description: 'Memory ID.', required: true),
          ],
        ),
      ],
    ];
  }

  /// Clear system prompt guide instructing local models how and when to invoke tools.
  static String buildToolGuidance(List<ToolSpec> specs) {
    if (specs.isEmpty) return '';
    final lines = specs.map((s) => '- `${s.name}`: ${s.description}').join('\n');
    return '''
You have access to real local tools. When the user asks any factual question — especially about people, personalities, names, organizations, places, releases, news, or verifiable facts — ALWAYS call `web_search` instead of relying on memory alone. When asked to read a link, run code, calculate exact values, inspect/search/edit authorized project files, or remember a preference, CALL the matching tool directly rather than explaining how to do it.

Available tools:
$lines

If native tool calling is unavailable, emit:
<tool_call>{"tool":"<name>","args":{...}}</tool_call>
Wait for the real tool result before giving your final answer. Never invent tool outputs or save secrets to memory.''';
  }
}
