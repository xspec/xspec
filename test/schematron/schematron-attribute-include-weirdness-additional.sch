<?xml version="1.0" encoding="UTF-8"?>
<sch:schema 
	xmlns:sch="http://purl.oclc.org/dsdl/schematron" 
	queryBinding="xslt3"
	schematronEdition="2025"
>
	<sch:let name="gv-features2" value="concat( gv-features, 'XProc' )"/>

	<sch:pattern id="pattern-feature-in-list2">
		<sch:rule id="rule-feature-in-list2" context="item">
			<sch:assert id="assert-feature-in-list2" test="contains( $gv-features2, ./text() )">Feature is not in list.</sch:assert>
		</sch:rule>
	</sch:pattern>

</sch:schema>
