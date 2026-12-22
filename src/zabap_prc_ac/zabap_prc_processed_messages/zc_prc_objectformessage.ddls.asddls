@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'Affected Object'
@Metadata.allowExtensions: true

@UI.headerInfo: { typeName: 'Affected Object',
                  typeNamePlural: 'Affected Objects',
                  title: { type: #STANDARD, value: 'ExternalProcessedObjectID' } }

define view entity ZC_PRC_ObjectForMessage
  as projection on ZR_PRC_ObjectForMessageTP
{
  key StepUUID,
  key MessageClass,
  key MessageNumber,
  key MessageSeverity,
  key MessageVariable1,
  key MessageVariable2,
  key MessageVariable3,
  key MessageVariable4,
  key MessageText,

      ProcessedObjectUUID,
      ExternalProcessedObjectID,
      ProcessName,
      StartState,
      EndState,
      MessageSeverityCode,
      CreatedBy,
      CreatedAt,

      _Message : redirected to parent ZC_PRC_Message
}
