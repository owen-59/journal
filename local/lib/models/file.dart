class FsFile {
  final bool isDir;
  final String name;
  final List<String> path;

  const FsFile({required this.path, required this.isDir, required this.name});
}
