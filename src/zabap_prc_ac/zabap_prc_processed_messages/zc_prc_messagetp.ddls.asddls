@AccessControl.authorizationCheck: #CHECK
@EndUserText.label: 'Message'
@Metadata.allowExtensions: true
@Search.searchable: true

@UI.headerInfo: { typeName: 'Message',
                  typeNamePlural: 'Messages',
                  title: { type: #STANDARD, value: 'MessageClass' },
                  description: { type: #STANDARD, value: 'MessageTextTranslated' } }

@UI.lineItem: [ { criticality: 'MessageSeverityCode' } ]

// The message that affects most objects first
@UI.presentationVariant: [ { sortOrder: [ { by: 'AffectedObjectCount', direction: #DESC } ],
                             visualizations: [ { type: #AS_LINEITEM } ] } ]

define root view entity ZC_PRC_MessageTP
  provider contract transactional_query
  as projection on ZR_PRC_MessageTP
{
  key MessageClass,
  key MessageNumber,
      // The app opens with the errors; the user can remove the filter
      @Consumption.filter.defaultValue: 'E'
  key MessageSeverity,
  key MessageVariable1,
  key MessageVariable2,
  key MessageVariable3,
  key MessageVariable4,
      // Persisted text (language of the processing user): search and filter only;
      // the facets stay on this element. A lower threshold also finds texts with
      // similar IDs (3000000002 for 3000000001).
      @Search.defaultSearchElement: true
      @Search.fuzzinessThreshold: 0.9
      @UI.lineItem: [ { position: 900, hidden: true } ]
      @UI.identification: null
  key MessageText,
      @ObjectModel.text.element: [ 'ProcessNameText' ]
      @UI.textArrangement: #TEXT_FIRST
  key ProcessName,

      @ObjectModel.virtualElementCalculatedBy: 'ABAP:ZCL_PRC_NAME_TEXT'
      @EndUserText.label: 'Process Text'
      virtual ProcessNameText : abap.char(60),

      // Displayed text in the logon language, colored by severity as in the list
      @ObjectModel.virtualElementCalculatedBy: 'ABAP:ZCL_PRC_MESSAGE_TEXT'
      @EndUserText.label: 'Message Text'
      @UI.lineItem: [ { position: 10,
                        importance: #HIGH,
                        criticality: 'MessageSeverityCode',
                        criticalityRepresentation: #WITH_ICON },
                      { position: 15,
                        type: #FOR_ACTION,
                        dataAction: 'resumeProcessing',
                        label: 'Resume Processing',
                        inline: true,
                        invocationGrouping: #ISOLATED },
                      // Selected messages in one save: an object with several of them is
                      // resumed once
                      { position: 16,
                        type: #FOR_ACTION,
                        dataAction: 'resumeProcessing',
                        label: 'Resume Processing',
                        invocationGrouping: #CHANGE_SET } ]
      // Resume also on the object page (header action), as in the processed object app
      @UI.identification: [ { position: 3,
                              qualifier: 'MSG_INFO',
                              criticality: 'MessageSeverityCode',
                              criticalityRepresentation: #WITH_ICON },
                            { position: 15,
                              type: #FOR_ACTION,
                              dataAction: 'resumeProcessing',
                              label: 'Resume Processing',
                              invocationGrouping: #ISOLATED } ]
      virtual MessageTextTranslated : zprc_message_text,

      MessageSeverityCode,
      AffectedObjectCount,

      // Groups without affected objects are hidden by default (they remain after a resume)
      @EndUserText.label: 'Has Affected Objects'
      @Consumption.filter.defaultValue: 'X'
      @UI.selectionField: [ { position: 40 } ]
      HasAffectedObjects,

      _ObjectsForMessage : redirected to composition child ZC_PRC_ObjectForMessageTP,
      _MessageSeverity
}
