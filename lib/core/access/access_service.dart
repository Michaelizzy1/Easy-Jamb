/// The one place that decides what is free.
/// Undated questions are always free. The server can change freeYears.
List<int> freeYears = [2015, 2016, 2017, 2018];
const freePracticeLimit = 20;

/// Questions the server has switched off.
Set<String> removedIds = {};
