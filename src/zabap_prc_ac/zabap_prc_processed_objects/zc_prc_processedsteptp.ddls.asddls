@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'Processed Step'
@Metadata.allowExtensions: true

@UI.headerInfo: { typeName: 'Processed Step',
                  typeNamePlural: 'Processed Steps',
                  title: { type: #STANDARD, value: 'MessageTextTranslated' } }

@UI.lineItem: [ { criticality: 'MessageSeverityCode' } ]

// Table on the object page of the processed object: the newest step first.
// Referenced by the facet (PRESENTATIONVARIANT_REFERENCE) - a table does not pick it up by itself.
@UI.presentationVariant: [ { qualifier: 'pvNewestFirst',
                             sortOrder: [ { by: 'CreatedAt', direction: #DESC } ],
                             visualizations: [ { type: #AS_LINEITEM } ] } ]

define view entity ZC_PRC_ProcessedStepTP
  as projection on ZR_PRC_ProcessedStepTP
{
  key StepUUID,

      ProcessedObjectUUID,
      @ObjectModel.text.element: [ 'StartStateText' ]
      @UI.textArrangement: #TEXT_FIRST
      StartState,
      @ObjectModel.virtualElementCalculatedBy: 'ABAP:ZCL_PRC_NAME_TEXT'
      @EndUserText.label: 'Start State Text'
      virtual StartStateText : abap.char(60),
      @ObjectModel.text.element: [ 'EndStateText' ]
      @UI.textArrangement: #TEXT_FIRST
      EndState,
      @ObjectModel.virtualElementCalculatedBy: 'ABAP:ZCL_PRC_NAME_TEXT'
      @EndUserText.label: 'End State Text'
      virtual EndStateText : abap.char(60),

      // Persisted header text (language of the processing user), not displayed
      @UI.identification: null
      @UI.lineItem: null
      @UI.hidden: true
      MessageText,

      // Displayed header text in the logon language
      @ObjectModel.virtualElementCalculatedBy: 'ABAP:ZCL_PRC_MESSAGE_TEXT'
      @EndUserText.label: 'Message Text'
      @UI.identification: [ { position: 20 } ]
      @UI.lineItem: [ { position: 20,
                        importance: #HIGH,
                        criticality: 'MessageSeverityCode',
                        criticalityRepresentation: #WITH_ICON } ]
      virtual MessageTextTranslated : zprc_message_text,

      MessageClass,
      MessageNumber,
      MessageSeverity,
      MessageSeverityCode,
      MessageVariable1,
      MessageVariable2,
      MessageVariable3,
      MessageVariable4,
      CreatedBy,
      CreatedAt,

      _ProcessedObject  : redirected to parent ZC_PRC_ProcessedObjectTP,
      _ProcessedMessage : redirected to composition child ZC_PRC_ProcessedMessageTP
}
