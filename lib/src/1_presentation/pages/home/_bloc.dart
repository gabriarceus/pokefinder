import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pokefinder/src/1_presentation/di/presentation_bloc_factory.dart';
import 'package:pokefinder/src/2_application/bloc/home_bloc/home_bloc.dart';

/// Provides a [HomeBloc] to [child], with [userInput] as the initial search
/// text.
///
/// When the route delivers a new [userInput] while Home is already mounted,
/// the same bloc receives it as a search input update: the loaded index and
/// the rest of the state survive.
class HomePageProvider extends StatefulWidget {
  const HomePageProvider({
    super.key,
    required this.userInput,
    required this.child,
  });

  final String userInput;
  final Widget child;

  @override
  State<HomePageProvider> createState() => _HomePageProviderState();
}

class _HomePageProviderState extends State<HomePageProvider> {
  late final HomeBloc _bloc = createHomeBloc(widget.userInput);

  @override
  void didUpdateWidget(covariant HomePageProvider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.userInput != oldWidget.userInput) {
      _bloc.add(SearchInputChanged(widget.userInput));
    }
  }

  @override
  void dispose() {
    _bloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(value: _bloc, child: widget.child);
  }
}
