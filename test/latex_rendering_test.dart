import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inline_ai/app/theme.dart';
import 'package:inline_ai/features/chat/widgets/panda_markdown.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

void main() {
  test('normalizeLatex collapses multiline indented display blocks and leaves code fences alone', () {
    const sample = '''
1. Subtract 2:
   \$\$
   20x = 22 - 2 \\implies 20x = 20
   \$\$

```python
price = "\$\$not_math\$\$"
```
''';
    final normalized = PandaMarkdownView.normalizeLatex(
      sample,
      isStreaming: false,
    );
    expect(normalized, contains(r'$$20x = 22 - 2 \implies 20x = 20$$'));
    expect(normalized, contains(r'price = "$$not_math$$"'));
    expect(
      PandaMarkdownView.latexWorkaround(r'a \implies b \iff \tfrac{1}{2}'),
      r'a \Rightarrow b \Leftrightarrow \frac{1}{2}',
    );
  });

  testWidgets('renders inline and multiline display LaTeX equations with Math widgets', (
    tester,
  ) async {
    const content = r'''
Le résultat de l'équation $20x + 2 = 22$ est **$x = 1$**.

### Step-by-Step Solution

1. Subtract 2 from both sides:
   $$
   20x = 22 - 2 \implies 20x = 20
   $$
2. Divide both sides by 20:
   $$
   x = \frac{20}{20} \implies x = 1
   $$
''';

    await tester.pumpWidget(
      ShadApp(
        theme: InlineAiTheme.dark(),
        home: const SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: PandaMarkdownView(data: content),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byWidgetPredicate((w) => w.runtimeType.toString() == 'Math'),
      findsWidgets,
    );
    expect(find.textContaining(r'\frac'), findsNothing);
    expect(find.textContaining(r'\implies'), findsNothing);
    expect(find.textContaining(r'$$'), findsNothing);
  });
}
