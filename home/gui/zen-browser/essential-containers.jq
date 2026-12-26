# Existing Personal (1) and Work (2) containers in the nixtop profile.
if (.spaces | length) > 0 then .spaces[0].containerTabId = 1 else . end
| if (.spaces | length) > 1 then .spaces[1] |= (.name = "Job" | .containerTabId = 2) else . end
| if .spaces[1].uuid != null then
    .spaces[1].uuid as $jobSpace
    | (.tabs[] | select(.zenEssential != true and .zenWorkspace == $jobSpace)).userContextId = 2
  else . end
|
def host:
  (.entries[-1].url // "")
  | [capture("^https?://(?:www\\.)?(?<host>[^/?#:]+)(?:[/?#:]|$)"; "i").host | ascii_downcase]
  | .[0] // "";

def homepage:
  (.entries[-1].url // "") | test("^https?://[^/?#]+/?([?#].*)?$"; "i");

.spaces[0].uuid as $personalSpace
| def demote:
    .zenEssential = false | .pinned = false | .groupId = null | .zenWorkspace = $personalSpace;

reduce [
  {id: "99c9e6d1-627b-4904-a5e1-01e89d808a49", title: "GitHub", host: "github.com"},
  {id: "3c9167a4-fb21-4dac-8f72-2e70150186bd", title: "ChatGPT", host: "chatgpt.com"},
  {id: "680f5992-06d3-4f4e-bb4f-02635fa680b1", title: "YouTube", host: "youtube.com"},
  {id: "f3582fd8-1357-4a60-b224-30962c017aa3", title: "Reddit", host: "reddit.com"}
][] as $site (.;
  (.tabs | to_entries | map(select(.value | host == $site.host))
    | sort_by([(.value | homepage | not), (.value.zenEssential != true), -(.value.lastAccessed // 0)])
    | .[0].key) as $existingIndex
  | if $existingIndex != null then .
  else .tabs += [{
    pinned: true,
    hidden: false,
    zenEssential: true,
    zenSyncId: ("{" + $site.id + "}"),
    zenWorkspace: null,
    groupId: null,
    userContextId: 1,
    entries: [{url: ("https://" + $site.host + "/"), title: $site.title}],
    index: 1,
    _zenPinnedInitialState: {entry: {url: ("https://" + $site.host + "/"), title: $site.title}}
  }]
  end
  | ($existingIndex // ((.tabs | length) - 1)) as $index
  | .tabs[$index] |= (
      .zenSyncId //= ("{" + $site.id + "}")
      | .zenEssential = true | .pinned = true | .hidden = false
      | .userContextId = 1 | .zenDefaultUserContextId = "true"
      | .groupId = null | .zenWorkspace = null
    )
  | .tabs[$index].zenSyncId as $keepId
  | (.tabs[] | select(.zenEssential == true and host == $site.host and .zenSyncId != $keepId)) |= demote
)
| (.tabs[] | select(.zenEssential == true and host != "chatgpt.com" and host != "github.com" and host != "reddit.com" and host != "youtube.com")) |= demote
| .tabs as $tabs
| .tabs = (
    ([$tabs[] | select(.zenEssential == true)]
      | sort_by(host as $host | ["github.com", "chatgpt.com", "youtube.com", "reddit.com"] | index($host)))
    + [$tabs[] | select(.zenEssential != true)]
  )
| if (.selected? // 0) > 0 then
    $tabs[.selected - 1] as $selectedTab
    | .selected = (.tabs | to_entries | map(select(.value == $selectedTab)) | .[0].key + 1)
  else . end
