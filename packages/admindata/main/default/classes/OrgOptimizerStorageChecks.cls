/**
 * Org Optimizer's storage findings in Org Checkup (`OrgOptimizerHealthCheckExtension`, admin
 * guide health-check.md): how much of the org's data and file storage and daily limits are
 * used, read by Core's `OrgLimitReader` (as the weekly admin digest reads them), and how many
 * records BarnCRM's own bookkeeping objects hold, which is what BarnCRM itself adds to data
 * storage.
 *
 * Read only. Asked only for a viewer who may manage settings (the extension checks). Record
 * counts are read in user mode and stop at a cap, because a COUNT() query spends one query row
 * per record it counts.
 */
public with sharing class OrgOptimizerStorageChecks {
	/** The most records counted per object; above it the finding says "more than". */
	@TestVisible
	private static final Integer COUNT_CAP = 10000;
	/** Salesforce counts most records as 2 KB of data storage. */
	private static final Decimal KB_PER_RECORD = 2;
	/** Limit use at or above these percentages is a warning, then an error. */
	@TestVisible
	private static final Integer WARNING_PERCENT = 80;
	@TestVisible
	private static final Integer ERROR_PERCENT = 95;
	/** BarnCRM's own objects that grow with use. */
	private static final List<SObjectType> OWN_OBJECTS = new List<SObjectType>{
		Data_Job__c.SObjectType,
		Import_Row__c.SObjectType,
		Import_Journal__c.SObjectType,
		Error_Log__c.SObjectType,
		Field_Usage_Snapshot__c.SObjectType
	};

	/** One of BarnCRM's own objects and what it adds to data storage. */
	public class OwnObject {
		public String apiName;
		public String label;
		public Integer records;
		/** True when the count stopped at the cap. */
		public Boolean moreThan;
		public Decimal estimatedMB;
	}

	/**
	 * The org's limits as one finding: each limit's use, the finding as serious as the most used
	 * one, with Archive Records (Record Finder, ready to archive) for a person who may archive.
	 * Null when the org reports no limit.
	 */
	public static HealthCheckService.Finding limitsFinding() {
		List<OrgLimitReader.LimitUse> uses = OrgLimitReader.all();
		if (uses.isEmpty()) {
			return null;
		}
		Integer highest = 0;
		List<String> lines = new List<String>();
		for (OrgLimitReader.LimitUse use : uses) {
			highest = Math.max(highest, use.getPercent());
			lines.add(
				limitLabel(use.getName()) +
					': ' +
					String.format(
						Label.Core_OrgOptimizer_LimitUsage,
						new List<Object>{ use.getUsed().format(), use.getMax().format(), use.getPercent() }
					)
			);
		}
		String severity = HealthCheckService.SEVERITY_INFO;
		if (highest >= ERROR_PERCENT) {
			severity = HealthCheckService.SEVERITY_ERROR;
		} else if (highest >= WARNING_PERCENT) {
			severity = HealthCheckService.SEVERITY_WARNING;
		}
		HealthCheckService.Finding finding = new HealthCheckService.Finding(
			'org_optimizer_storage_limits',
			Label.Core_OrgOptimizer_Storage,
			BarnHelp.text('AdminData', 'Core_OrgOptimizer_LimitsDetail', new List<Object>{ String.join(lines, '; ') }),
			severity,
			HealthCheckService.CATEGORY_ORG_SHAPE
		);
		if (BulkDeleteController.hasPermission()) {
			finding.withFix(
				Label.Core_Archive_Title,
				'/lightning/n/' +
					NamespaceUtil.qualify('Record_Finder') +
					'?' +
					NamespaceUtil.stateKey('tool') +
					'=archive'
			);
		}
		return finding;
	}

	/**
	 * What BarnCRM's own objects add to data storage, as one information finding, with View
	 * Archived Records (the Archive and Backup tab) for a person who may open them. Null when no
	 * object is readable.
	 */
	public static HealthCheckService.Finding ownObjectsFinding() {
		List<String> lines = new List<String>();
		for (OwnObject own : ownObjects()) {
			String records = own.moreThan
				? String.format(Label.Core_HealthCheck_OrphansMoreThan, new List<Object>{ COUNT_CAP.format() })
				: own.records.format();
			lines.add(
				BarnHelp.text(
					'AdminData',
					'Core_OrgOptimizer_OwnLine',
					new List<Object>{ own.label, records, own.estimatedMB.format() }
				)
			);
		}
		if (lines.isEmpty()) {
			return null;
		}
		HealthCheckService.Finding finding = new HealthCheckService.Finding(
			'org_optimizer_barncrm_storage',
			Label.Core_OrgOptimizer_OwnHeading,
			BarnHelp.text('AdminData', 'Core_OrgOptimizer_OwnDetail', new List<Object>{ String.join(lines, '; ') }),
			HealthCheckService.SEVERITY_INFO,
			HealthCheckService.CATEGORY_ORG_SHAPE
		);
		if (ArchiveViewerService.allowed()) {
			finding.withFix(
				BarnHelp.text('AdminData', 'Core_OrgOptimizer_ViewArchived'),
				'/lightning/n/' +
					NamespaceUtil.qualify('Archive_And_Backup') +
					'?' +
					NamespaceUtil.stateKey('panel') +
					'=archived'
			);
		}
		return finding;
	}

	/** BarnCRM's own objects the person can read, each counted up to the cap. */
	public static List<OwnObject> ownObjects() {
		List<OwnObject> result = new List<OwnObject>();
		for (SObjectType type : OWN_OBJECTS) {
			DescribeSObjectResult describe = type.getDescribe(SObjectDescribeOptions.DEFERRED);
			if (!describe.isAccessible() || HealthCheckService.nearLimits()) {
				continue;
			}
			Integer counted = countUpTo(describe.getName());
			OwnObject own = new OwnObject();
			own.apiName = describe.getName();
			own.label = describe.getLabelPlural();
			own.moreThan = counted > COUNT_CAP;
			own.records = Math.min(counted, COUNT_CAP);
			own.estimatedMB = (own.records * KB_PER_RECORD / 1024).setScale(1);
			result.add(own);
		}
		return result;
	}

	/** A limit's name as people read it. */
	private static String limitLabel(String name) {
		switch on name {
			when 'DataStorageMB' {
				return Label.Core_OrgOptimizer_LimitDataStorage;
			}
			when 'FileStorageMB' {
				return Label.Core_OrgOptimizer_LimitFileStorage;
			}
			when 'DailyApiRequests' {
				return Label.Core_OrgOptimizer_LimitApiRequests;
			}
			when 'DailyAsyncApexExecutions' {
				return Label.Core_OrgOptimizer_LimitAsyncApex;
			}
			when 'SingleEmail' {
				return Label.Core_OrgOptimizer_LimitSingleEmail;
			}
			when else {
				return name;
			}
		}
	}

	/** Counts at most COUNT_CAP + 1 records, as the person. */
	private static Integer countUpTo(String objectName) {
		Integer readUpTo = COUNT_CAP + 1;
		return Database.countQueryWithBinds(
			'SELECT COUNT() FROM ' + objectName + ' LIMIT :readUpTo',
			new Map<String, Object>{ 'readUpTo' => readUpTo },
			AccessLevel.USER_MODE
		);
	}
}
