"! <p class="shorttext synchronized">Installed version of ABAP-PRC</p>
"! Read the constant; do not implement this interface.
INTERFACE zif_prc_version
  PUBLIC.

  "! Version of the installed ABAP Processing Center (ABAP-PRC) as MAJOR.MINOR.PATCH, the
  "! same as the Git tag without the leading v. Not the version of a process or of the
  "! SAP release.
  "! <br/>
  "! To compare with greater or less, split at the dots and compare the parts as
  "! integers: as text, 1.10.0 is less than 1.9.0.
  CONSTANTS co_version TYPE string VALUE `1.0.0`.

ENDINTERFACE.
