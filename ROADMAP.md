# Roadmap

The roadmap reflects current plans and may change at any time – no guarantee of features, scope or dates. Detailed
items and bugs live in [GitHub Issues](https://github.com/brandeis-consulting/abap-prc/issues).

Supported: SAP S/4HANA 2023 and 2025, on premise or as SAP S/4HANA Cloud Private Edition. **SAP S/4HANA Cloud Public
Edition and SAP BTP, ABAP Environment are not planned for now.**

## 2027

Planned topics for the next releases, grouped by area.

| Area | Topic | What |
| --- | --- | --- |
| Demos | Inbound scenarios | One demo per protocol: IDoc, RFC, OData and SOAP. |
| Demos | Excel and CSV import | A staging app to check and correct the data, then processing with retry. |
| Demos | Workflow | A workflow event starts a PRC process. |
| Functional extensions | Hierarchical processes | Processes with several processed objects, organized as parent and child. |
| Functional extensions | Fiori notifications | For example when a run is finished. |
| Functional extensions | Configuration | Transportable process settings. |
| Qualities | Troubleshooting | Simple debugging and integrated tracing. |
| Qualities | Performance | Faster mass processing with BAPIs and RAP business objects. |
| Qualities | Testability | Higher test coverage and an overall authorization concept. |

## Later

- **Open-source namespace** instead of the `Z` namespace – needs a new major version and a migration path.
- **An MCP server for ABAP-PRC:** list failed objects, explain errors, resume, start runs.

## How to influence the roadmap

Open an [issue](https://github.com/brandeis-consulting/abap-prc/issues) with your use case. See
[CONTRIBUTING.md](CONTRIBUTING.md).
